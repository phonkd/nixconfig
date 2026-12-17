#!/usr/bin/env python3
"""Review desktop app releases and update pins in nixconfig (stable by default)."""

import argparse
import fcntl
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
REPOSITORIES = {
    "WordCraft": "storytold/wordcraft",
    "GridCraft": "storytold/gridcraft",
    "DeckCraft": "storytold/deckcraft",
    "RustyTeams": "danieldaeschle/rusty-teams",
    "Spotifast": "crmne/spotifast",
}
VERSION = r"[0-9][0-9A-Za-z.+-]*"
SHA256 = r"[0-9a-f]{64}"
SRI_SHA256 = r"sha256-[A-Za-z0-9+/]{43}="


def pick(prompt, rows, *options):
    result = subprocess.run(
        ["fzf", "--no-multi", "--no-sort", "--prompt", prompt, *options],
        input="\n".join(rows) + "\n",
        text=True,
        stdout=subprocess.PIPE,
        env={**os.environ, "FZF_DEFAULT_OPTS": "", "FZF_DEFAULT_OPTS_FILE": ""},
    )
    if result.returncode in (1, 130):
        return None
    result.check_returncode()
    return result.stdout.rstrip("\n")


def asset_url(repository, version):
    name = repository.split("/")[1]
    suffix = "x86_64.AppImage" if name == "spotifast" else "linux-x86_64.flatpak"
    return f"https://github.com/{repository}/releases/download/v{version}/{name}-{version}-{suffix}"


def releases(repository, current, unstable):
    response = subprocess.check_output(
        ["gh", "api", "--hostname", "github.com", "--paginate", "--slurp",
         f"repos/{repository}/releases?per_page=100"],
        text=True,
    )
    stable = {}
    prereleases = {}
    latest = None
    published = (
        release for page in json.loads(response) for release in page
        if not release["draft"] and release["published_at"]
    )
    for release in sorted(published, key=lambda entry: entry["published_at"], reverse=True):
        tag = release["tag_name"]
        if not re.fullmatch(f"v{VERSION}", tag):
            continue
        version = tag[1:]
        url = asset_url(repository, version)
        if not any(asset["browser_download_url"] == url for asset in release["assets"]):
            continue
        date = release["published_at"][:10]
        pinned = "  (pinned)" if version == current else ""
        if latest is None and (unstable or not release["prerelease"]):
            channel = "pre-release" if release["prerelease"] else "stable"
            latest = (version, channel)
        if release["prerelease"]:
            prereleases[f"{tag:<20} {date}  pre-release{pinned}"] = version
        else:
            stable[f"{tag:<20} {date}  stable{pinned}"] = version
    return latest, stable | prereleases


def find_pin(app, repository, source):
    if app == "RustyTeams":
        scope = rf'(?m)^[ \t]*rustyTeamsVersion = "(?P<version>{VERSION})";\n'
        scope += rf'[ \t]*rustyTeamsSha256 = "(?P<checksum>{SHA256})";$'
        matches = list(re.finditer(scope, source))
        template = asset_url(repository, "${rustyTeamsVersion}")
        if len(matches) != 1 or source.count(f'url = "{template}";') != 1:
            raise ValueError("Expected RustyTeams version, checksum, and bundle URL in the Nix module")
        pin = matches[0]
        return pin, pin["version"], pin["checksum"]
    if app == "Spotifast":
        template = re.escape(asset_url(repository, "${spotifastVersion}"))
        scope = rf'(?m)^[ \t]*spotifastVersion = "(?P<version>{VERSION})";\n'
        scope += rf'[ \t]*spotifastSrc = pkgs\.fetchurl \{{\n[ \t]*url = "{template}";\n'
        scope += rf'[ \t]*hash = "(?P<checksum>{SRI_SHA256})";$'
        matches = list(re.finditer(scope, source))
        if len(matches) != 1:
            raise ValueError("Expected Spotifast version, checksum, and AppImage URL in the Nix module")
        pin = matches[0]
        return pin, pin["version"], pin["checksum"]

    app_id = re.escape(f"ai.storyteller.{app.lower()}")
    blocks = list(re.finditer(
        rf'(?ms)^(?P<indent>[ \t]*)\{{\n[ \t]*appId = "{app_id}";.*?^(?P=indent)\}}$',
        source,
    ))
    if len(blocks) != 1:
        raise ValueError(f"Expected one Nix bundle entry for {app}")
    pin = blocks[0]
    block = pin[0]
    url_pattern = re.escape(asset_url(repository, "VERSION"))
    url_pattern = url_pattern.replace("VERSION", f"(?P<version>{VERSION})", 1)
    url_pattern = url_pattern.replace("VERSION", "(?P=version)", 1)
    versions = re.findall(rf'(?m)^[ \t]*url = "{url_pattern}";$', block)
    checksums = re.findall(rf'(?m)^[ \t]*sha256 = "({SHA256})";$', block)
    if len(versions) != 1 or len(checksums) != 2 or checksums[0] != checksums[1]:
        raise ValueError(f"Expected one bundle URL and two matching checksums for {app}")
    return pin, versions[0], checksums[0]


def write_update(path, original, updated):
    # Serialize writes from two copies of this script, even across atomic renames.
    directory = os.open(path.parent, os.O_RDONLY)
    try:
        fcntl.flock(directory, fcntl.LOCK_EX)
        if path.read_text() != original:
            raise ValueError(f"{path.relative_to(ROOT)} changed during selection; run again")
        with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as temp:
            temporary = Path(temp.name)
            try:
                temp.write(updated)
                temp.close()
                temporary.chmod(path.stat().st_mode & 0o777)
                temporary.replace(path)
            finally:
                temporary.unlink(missing_ok=True)
    finally:
        os.close(directory)


def update_app(app, unstable):
    repository = REPOSITORIES[app]
    module = "modules/work/default.nix" if app == "RustyTeams" else "modules/desktop.nix"
    path = ROOT / module
    source = path.read_text()
    pin, current, checksum = find_pin(app, repository, source)
    latest, choices = releases(repository, current, unstable)
    if not choices:
        raise ValueError(f"No releases with the expected x86_64 Linux download found for {app}")

    if latest:
        version, channel = latest
        proposal = f"v{current} → v{version} (latest {channel})"
    else:
        version = current
        proposal = f"v{current} (no stable release)"
    header = "Enter: confirm   e: choose version   s: skip app   Esc: stop"
    while True:
        decision = pick(f"{app} > ", [proposal], "--disabled", "--expect=e,s", "--header", header)
        if decision is None:
            return False
        key = decision.partition("\n")[0]
        if key == "s":
            return True
        if key != "e":
            break
        selected = pick(f"{app} release > ", choices, "--header", "Enter: confirm   Esc: back")
        if selected is not None:
            version = choices[selected]
            break

    if version == current:
        print(f"{app} is already pinned to v{current}.")
        return True

    url = asset_url(repository, version)
    new_checksum = subprocess.check_output(
        ["nix-prefetch-url", "--type", "sha256", url], text=True,
    ).strip()
    hash_format = "sri" if app == "Spotifast" else "base16"
    new_checksum = subprocess.check_output(
        ["nix", "hash", "convert", "--hash-algo", "sha256", "--to", hash_format, new_checksum],
        text=True,
    ).strip()
    if not re.fullmatch(SRI_SHA256 if hash_format == "sri" else SHA256, new_checksum):
        raise ValueError(f"Nix did not return a SHA-256 in {hash_format} format")

    block = pin[0]
    if app in ("RustyTeams", "Spotifast"):
        for field, value in (("checksum", new_checksum), ("version", version)):
            start, end = pin.span(field)
            block = block[:start - pin.start()] + value + block[end - pin.start():]
    else:
        block = block.replace(f'"{asset_url(repository, current)}"', f'"{url}"', 1)
        block = block.replace(f'sha256 = "{checksum}"', f'sha256 = "{new_checksum}"')
    write_update(path, source, source[:pin.start()] + block + source[pin.end():])
    print(f"{app}: v{current} → v{version} in {module}. Review the diff before rebuilding.")
    return True


def main():
    parser = argparse.ArgumentParser(prog="slop-update", description=__doc__)
    parser.add_argument("--unstable", action="store_true",
                        help="propose the newest compatible release, including pre-releases")
    parser.add_argument("app", nargs="?", choices=REPOSITORIES, help="review only this app (default: all apps)")
    args = parser.parse_args()
    try:
        for app in (args.app,) if args.app else REPOSITORIES:
            if not update_app(app, args.unstable):
                break
    except (OSError, subprocess.CalledProcessError, ValueError) as error:
        parser.exit(1, f"{parser.prog}: {error}\n")
    except KeyboardInterrupt:
        parser.exit(130, "\n")


if __name__ == "__main__":
    main()

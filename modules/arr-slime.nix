{
  self,
  inputs,
  ...
}:
{
  flake.nixosModules."homelab-arr-slime" =
    {
      config,
      pkgs,
      lib,
      noughtyLib,
      ...
    }:
    {
      imports = [ inputs.nixflix.nixosModules.default ];

      config = lib.mkMerge [
        # ── Routing + dashboard intent ────────────────────────────────
        # Lives on the reverse-proxy host (201), because that's where
        # traefik and homepage actually run and read config.phonkds.modules.
        # The ip values point at 192.168.3.203, so 201 routes across to the
        # media-server VM.
        (lib.mkIf (noughtyLib.hostHasTag "reverse-proxy") {
          phonkds.modules = {
            jellyfin = {
              ip = "192.168.3.203";
              port = 8096;
              dashboard.enable = true;
              dashboard.widget = {
                type = "jellyfin";
                url = "http://192.168.3.203:8096";
                key = "{{HOMEPAGE_VAR_JELLYFIN_KEY}}";
                enableBlocks = true;
              };
              traefik = {
                enable = true;
                domain = "jellyfin.w.phonkd.net";
                auth = false;
                ipfilter = false;
              };
            };
            sonarr = {
              ip = "192.168.3.203";
              port = 8989;
              dashboard.enable = true;
              dashboard.widget = {
                type = "sonarr";
                url = "http://192.168.3.203:8989";
                key = "{{HOMEPAGE_VAR_SONARR_KEY}}";
              };
              traefik = {
                enable = true;
                domain = "sonarr.home.phonkd.net";
                auth = false;
                ipfilter = true;
              };
            };
            prowlarr = {
              ip = "192.168.3.203";
              port = 9696;
              dashboard.enable = true;
              dashboard.widget = {
                type = "prowlarr";
                url = "http://192.168.3.203:9696";
                key = "{{HOMEPAGE_VAR_PROWLARR_KEY}}";
              };
              traefik = {
                enable = true;
                domain = "prowlarr.home.phonkd.net";
                auth = false;
                ipfilter = true;
              };
            };
            sabnzbd = {
              ip = "192.168.3.203";
              port = 8080;
              dashboard.enable = true;
              dashboard.widget = {
                type = "sabnzbd";
                url = "http://192.168.3.203:8080";
                key = "{{HOMEPAGE_VAR_SABNZBD_KEY}}";
                fields = [
                  "rate"
                  "queue"
                  "timeleft"
                ];
              };
              traefik = {
                enable = true;
                domain = "sabnzbd.home.phonkd.net";
                auth = false;
                ipfilter = true;
              };
            };
            seerr = {
              ip = "192.168.3.203";
              port = 5055;
              dashboard.enable = true;
              dashboard.widget = {
                type = "jellyseerr";
                url = "http://192.168.3.203:5055";
                key = "{{HOMEPAGE_VAR_SEERR_KEY}}";
              };
              traefik = {
                enable = true;
                domain = "seerr.home.phonkd.net";
                # Jellyseerr has its own login (and its own Jellyfin-backed
                # accounts), so authelia is the outer lock only: bypassed from
                # `internal`, deny otherwise. See the access_control rule
                # naming this domain in authelia.nix. The rest of the *arr
                # stack stays auth = false — same reasoning, they all carry
                # their own auth, and none of them is reachable from outside.
                auth = true;
                ipfilter = true;
              };
            };
            radarr = {
              ip = "192.168.3.203";
              port = 7878;
              dashboard.enable = true;
              dashboard.widget = {
                type = "radarr";
                url = "http://192.168.3.203:7878";
                key = "{{HOMEPAGE_VAR_RADARR_KEY}}";
              };
              traefik = {
                enable = true;
                domain = "radarr.home.phonkd.net";
                auth = false;
                ipfilter = true;
              };
            };
            lidarr = {
              ip = "192.168.3.203";
              port = 8686;
              dashboard.enable = true;
              dashboard.widget = {
                type = "lidarr";
                url = "http://192.168.3.203:8686";
                key = "{{HOMEPAGE_VAR_LIDARR_KEY}}";
              };
              traefik = {
                enable = true;
                domain = "lidarr.home.phonkd.net";
                auth = false;
                ipfilter = true;
              };
            };
            slskd = {
              ip = "192.168.3.203";
              port = 5030;
              dashboard.enable = true;
              dashboard.widget = {
                type = "slskd";
                url = "http://192.168.3.203:5030";
                key = "{{HOMEPAGE_VAR_SLSKD_KEY}}";
              };
              traefik = {
                enable = true;
                domain = "slskd.home.phonkd.net";
                auth = false;
                ipfilter = true;
              };
            };
          };

          # Homepage runs on the reverse-proxy host, so the widget api-keys
          # belong here, not on the media-server. All keys live in the shared
          # global secrets file, so they decrypt on both hosts.
          sops.secrets."sabnzbd-api-key" = { };
          sops.secrets."sonarr-api-key" = { };
          sops.secrets."radarr-api-key" = { };
          sops.secrets."lidarr-api-key" = { };
          sops.secrets."prowlarr-api-key" = { };
          sops.secrets."seerr-api-key" = { };
          sops.secrets."jellyfin-api-key" = { };
          sops.secrets."slskd-api-key" = { };

          sops.templates."homepage.env".content = ''
            HOMEPAGE_VAR_SABNZBD_KEY=${config.sops.placeholder."sabnzbd-api-key"}
            HOMEPAGE_VAR_SONARR_KEY=${config.sops.placeholder."sonarr-api-key"}
            HOMEPAGE_VAR_RADARR_KEY=${config.sops.placeholder."radarr-api-key"}
            HOMEPAGE_VAR_LIDARR_KEY=${config.sops.placeholder."lidarr-api-key"}
            HOMEPAGE_VAR_PROWLARR_KEY=${config.sops.placeholder."prowlarr-api-key"}
            HOMEPAGE_VAR_SEERR_KEY=${config.sops.placeholder."seerr-api-key"}
            HOMEPAGE_VAR_JELLYFIN_KEY=${config.sops.placeholder."jellyfin-api-key"}
            HOMEPAGE_VAR_SLSKD_KEY=${config.sops.placeholder."slskd-api-key"}
          '';

          services.homepage-dashboard = {
            environmentFiles = [ config.sops.templates."homepage.env".path ];
          };
        })

        # ── Media workloads ───────────────────────────────────────────
        # The actual *arr/jellyfin/sabnzbd services live on the
        # media-server host (203-media).
        (lib.mkIf (noughtyLib.hostHasTag "media-server") {
          # extraInputRules requires the nftables backend.
          networking.nftables.enable = true;
          # Open every port to the reverse-proxy host (201) only.
          # This rule, not the bind address, is what keeps the web UIs below
          # private: since nixflix 4.0 they default to 127.0.0.1, where 201's
          # traefik and homepage can't reach them (502), so each one is bound
          # to 0.0.0.0 explicitly. Not via nixflix's `openFirewall`, which
          # would also open the port to the whole LAN and the tailnet.
          networking.firewall.extraInputRules = ''
            ip saddr 192.168.3.201 accept
          '';

          sops.secrets."sonarr-api-key" = { };
          sops.secrets."sonarr-password" = { };
          sops.secrets."radarr-api-key" = { };
          sops.secrets."radarr-password" = { };
          sops.secrets."lidarr-api-key" = { };
          sops.secrets."lidarr-password" = { };
          sops.secrets."slskd-slsk-username" = { };
          sops.secrets."slskd-slsk-password" = { };
          sops.secrets."slskd-web-username" = { };
          sops.secrets."slskd-web-password" = { };
          sops.secrets."slskd-api-key" = { };
          sops.secrets."prowlarr-api-key" = { };
          sops.secrets."prowlarr-password" = { };
          sops.secrets."nzblife-api-key" = { };
          sops.secrets."nzbgeek-api-key" = { };
          sops.secrets."scenenzbs-api-key" = { };
          sops.secrets."sabnzbd-api-key" = { };
          sops.secrets."sabnzbd-nzb-key" = { };
          sops.secrets."sabnzbduser" = { };
          sops.secrets."sabnzbdpw" = { };
          sops.secrets."seerr-api-key" = { };
          sops.secrets."jellyfin-api-key" = { };
          sops.secrets."jellyfin-admin-password" = { };
          systemd.tmpfiles.rules = [
            "d /mnt/solo-sata/nixflix/downloads/usenet 0755 root root -"
            # SABnzbd only creates a category's complete/ folder once a download
            # of that category has actually finished, so an *arr that has never
            # had a successful grab probes a path that isn't there and reports
            # it as the generic "cannot see this directory / permissions error"
            # health warning — what lidarr was hitting. Create them up front.
            # sabnzbd:media 0775 matches the dirs sabnzbd made itself, and lets
            # the *arr (all gid media) import and clean up afterwards.
            "d /mnt/solo-sata/nixflix/downloads/usenet/complete 0775 sabnzbd media -"
            "d /mnt/solo-sata/nixflix/downloads/usenet/complete/lidarr 0775 sabnzbd media -"
            "d /mnt/solo-sata/nixflix/downloads/usenet/complete/sonarr 0775 sabnzbd media -"
            "d /mnt/solo-sata/nixflix/downloads/usenet/complete/radarr 0775 sabnzbd media -"
            "d /mnt/solo-sata/nixflix/downloads/usenet/complete/prowlarr 0775 sabnzbd media -"
            "d /mnt/solo-sata/nixflix/music 0775 slskd media -"
            "d /mnt/solo-sata/nixflix/downloads/slskd 0755 slskd slskd -"
            "d /mnt/solo-sata/nixflix/downloads/slskd/complete 0755 slskd slskd -"
            "d /mnt/solo-sata/nixflix/downloads/slskd/incomplete 0755 slskd slskd -"
          ];

          nixflix = {
            # globals = {
            #   libraryOwner.group = "nixflix";
            # };
            enable = true;
            stateDir = "/var/lib/nixflix";
            mediaDir = "/mnt/solo-sata/nixflix";
            #mediausers = [ "nixflix" ];
            downloadsDir = "/mnt/solo-sata/nixflix/downloads";

            sonarr = {
              enable = true;
              # See prowlarr below.
              settings.server.allowedHosts = "sonarr.home.phonkd.net,192.168.3.203";
              settings.server.bindAddress = "0.0.0.0";
              config = {
                apiKey._secret = "/run/secrets/sonarr-api-key";
                hostConfig = {
                  username = "phonkd";
                  password._secret = "/run/secrets/sonarr-password";
                  authenticationRequired = "disabledForLocalAddresses";
                };
              };
            };
            radarr = {
              enable = true;
              # See prowlarr below.
              settings.server.allowedHosts = "radarr.home.phonkd.net,192.168.3.203";
              settings.server.bindAddress = "0.0.0.0";
              config = {
                apiKey._secret = "/run/secrets/radarr-api-key";
                hostConfig = {
                  username = "phonkd";
                  password._secret = "/run/secrets/radarr-password";
                  authenticationRequired = "disabledForLocalAddresses";
                };
              };
            };
            lidarr = {
              enable = true;
              # See prowlarr below.
              settings.server.allowedHosts = "lidarr.home.phonkd.net,192.168.3.203";
              settings.server.bindAddress = "0.0.0.0";
              config = {
                apiKey._secret = "/run/secrets/lidarr-api-key";
                hostConfig = {
                  username = "phonkd";
                  password._secret = "/run/secrets/lidarr-password";
                  authenticationRequired = "disabledForLocalAddresses";
                };
              };
            };

            prowlarr = {
              enable = true;
              # Servarr requires Allowed Hosts whenever 'Authentication Required'
              # isn't 'Enabled', and since Prowlarr 3 / Sonarr 5 / Radarr 7
              # (nixos-26.11) it must hold a real host name: 0.0.0.0 -- the
              # any-host wildcard that used to pass -- is stripped as a bind
              # address, and empty fails the same rule. nixflix echoes the app's
              # current value back in its host-config PUT and has no option of
              # its own, so it is set here (env var, which beats config.xml).
              # Requests for localhost, 127.0.0.1, [::1] and the machine's own
              # hostname are always accepted (nixflix's own units use
              # 127.0.0.1). Anything else is a 400, so list what 201 sends:
              # the app's domain (traefik passes the client's Host header) and
              # 192.168.3.203 (homepage's widget calls the IP directly).
              settings.server.allowedHosts = "prowlarr.home.phonkd.net,192.168.3.203";
              # Reachable from 201; see the firewall rule above. Through the
              # env var on purpose, NOT hostConfig.bindAddress: nixflix's
              # wait-for-api and *-config units curl http://<bindAddress>, and
              # `Host: 0.0.0.0` is a 400 that Allowed Hosts can't admit (the
              # app strips 0.0.0.0 from it), so every *-config unit times out
              # and the deploy rolls back -- seen live. hostConfig.bindAddress
              # stays 127.0.0.1 for nixflix's own calls; the env var beats the
              # config.xml value it writes.
              # WORKAROUND, removable once nixflix#465 is merged and flake.lock's
              # nixflix includes it (https://github.com/kiriwalawren/nixflix/pull/465:
              # its units call 127.0.0.1 for a 0.0.0.0 bind): replace
              # `settings.server.bindAddress` here and on sonarr/radarr/lidarr
              # with `config.hostConfig.bindAddress = "0.0.0.0"`, and trim this
              # comment. Allowed Hosts stays as is.
              settings.server.bindAddress = "0.0.0.0";
              config = {
                apiKey._secret = "/run/secrets/prowlarr-api-key";
                hostConfig = {
                  username = "phonkd";
                  password._secret = "/run/secrets/prowlarr-password";
                  authenticationRequired = "disabledForLocalAddresses";
                };
                indexers = [
                  {
                    name = "Nzb.life";
                    apiKey._secret = "/run/secrets/nzblife-api-key";
                  }
                  {
                    name = "NZBgeek";
                    apiKey._secret = "/run/secrets/nzbgeek-api-key";
                  }
                  {
                    name = "Generic Newznab";
                    #implementationName = "Generic Newznab;

                    baseUrl = "https://treasure-maps.com/";
                    apiKey._secret = "/run/secrets/scenenzbs-api-key";
                    #appProfileId = 1;
                  }
                ];
              };
            };

            usenetClients.sabnzbd = {
              enable = true;
              # 5.1.3 fixes the 5.1.2 API-auth bypass and archive/PAR2 RCE.
              package =
                let
                  sabnzbdPkgs = import inputs.nixpkgs-unstable {
                    system = pkgs.stdenv.hostPlatform.system;
                    # This package set does not inherit the host's license
                    # policy. SABnzbd's native wrapper requires unrar.
                    config.allowUnfreePredicate = pkg: lib.getName pkg == "unrar";
                  };
                in
                sabnzbdPkgs.sabnzbd;
              settings.misc.port = 8080;
              # Reachable from 201; see the firewall rule above. IP Host
              # headers (homepage's widget) always pass SABnzbd's hostname
              # check; traefik's needs the whitelist entry.
              settings.misc.host = "0.0.0.0";
              settings.misc.host_whitelist = "sabnzbd.home.phonkd.net";
              # SABnzbd's own `inet_exposure` guard (default 0 = no external
              # access) reads the *forwarded* client IP, not the TCP peer, so a
              # request arriving through traefik is judged by whoever started
              # it. With `local_ranges` empty it falls back to "is this a
              # private address?", and the tailnet's 100.64.0.0/10 is CGNAT
              # space rather than RFC1918 — so a tailnet client is treated
              # exactly like 8.8.8.8 and gets a bare "External internet access
              # denied" 403. Verified live from 201: X-Forwarded-For
              # 192.168.3.50 -> 200, 100.64.0.6 -> 403, 8.8.8.8 -> 403.
              # Spell out the ranges we consider local instead. These are
              # startswith prefixes, not CIDRs — SABnzbd does string matching.
              # Mirrors the tailnet entry in traefik's `ip-filter` middleware.
              settings.misc.local_ranges = "192.168.,100.64.,10.,127.0.0.1";
              settings.misc.api_key = {
                _secret = "/run/secrets/sabnzbd-api-key";
              };
              settings.misc.nzb_key = {
                _secret = "/run/secrets/sabnzbd-nzb-key";
              };
              settings.servers = [
                {
                  name = "newshosting";
                  displayname = "Newshosting";
                  host = "news.newshosting.com";
                  port = 563;
                  ssl = true;
                  connections = 50;
                  username._secret = "/run/secrets/sabnzbduser";
                  password._secret = "/run/secrets/sabnzbdpw";
                }
              ];
            };

            seerr = {
              enable = true;
              # 3.5 includes the avatar traversal and credential-disclosure
              # fixes and is required by the current nixflix module.
              package = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.seerr;
              # Reachable from 201; see the firewall rule above.
              bindAddress = "0.0.0.0";
              apiKey._secret = "/run/secrets/seerr-api-key";
              sonarr.main = {
                apiKey._secret = "/run/secrets/sonarr-api-key";
                activeDirectory = "/mnt/solo-sata/nixflix/tv";
                isDefault = true;
                syncEnabled = true;
              };
            };

            jellyfin = {
              enable = true;
              # 12.2 fixes the legacy HLS directory boundary. The database was
              # migrated offline before selecting it (see the migration plan).
              package = inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}.jellyfin;
              apiKey._secret = "/run/secrets/jellyfin-api-key";
              # Reachable from 201; see the firewall rule above. nixflix maps
              # the wildcard back to 127.0.0.1 for its own API calls.
              network.localNetworkAddresses = [ "0.0.0.0" ];
              users.phonkd = {
                password._secret = "/run/secrets/jellyfin-admin-password";
                policy.isAdministrator = true;
              };
              encoding = {
                enableHardwareEncoding = true;
                hardwareAccelerationType = "nvenc";
                enableTonemapping = true;
              };
            };
          };

          sops.templates."slskd.env" = {
            content = ''
              SLSKD_SLSK_USERNAME=${config.sops.placeholder."slskd-slsk-username"}
              SLSKD_SLSK_PASSWORD=${config.sops.placeholder."slskd-slsk-password"}
              SLSKD_USERNAME=${config.sops.placeholder."slskd-web-username"}
              SLSKD_PASSWORD=${config.sops.placeholder."slskd-web-password"}
              SLSKD_API_KEY=role=ReadOnly;cidr=192.168.3.201/32;${config.sops.placeholder."slskd-api-key"}
            '';
            owner = "slskd";
          };

          services.slskd = {
            enable = true;
            openFirewall = true;
            domain = null;
            environmentFile = config.sops.templates."slskd.env".path;
            settings = {
              flags.force_share_scan = false;
              shares = {
                directories = [ "/mnt/solo-sata/nixflix/music" ];
                filters = [
                  "\\.ini$"
                  "Thumbs.db$"
                  "\\.DS_Store$"
                ];
              };
              rooms = [ ];
              soulseek.description = "slskd";
              # `global` before slskd 0.25 (nixos-26.11).
              transfers = {
                upload = {
                  slots = 10;
                  speed_limit = 2147483647;
                };
                download = {
                  slots = 10;
                  speed_limit = 2147483647;
                };
              };
              filters.search.request = [ ];
              retention = {
                transfers = {
                  upload = {
                    succeeded = 2147483647;
                    errored = 2147483647;
                    cancelled = 2147483647;
                  };
                  download = {
                    succeeded = 2147483647;
                    errored = 2147483647;
                    cancelled = 2147483647;
                  };
                };
                files = {
                  complete = 2147483647;
                  incomplete = 2147483647;
                };
              };
              directories = {
                downloads = "/mnt/solo-sata/nixflix/downloads/slskd/complete";
                incomplete = "/mnt/solo-sata/nixflix/downloads/slskd/incomplete";
              };
            };
          };

          # The Seerr settings endpoint tests Jellyfin's authenticated API.
          # Wait for Jellyfin's ExecStartPost readiness before configuring it.
          systemd.services.seerr-jellyfin = {
            after = [ "jellyfin.service" ];
            requires = [ "jellyfin.service" ];
          };

          # Upstream nixflix bug: seerr-sonarr.service hard-codes a Requires
          # on seerr-radarr.service even when radarr is disabled, blocking
          # the oneshot from running. Force-drop the bad ref, plus add
          # restart behaviour so transient API failures retry.
          systemd.services.seerr-sonarr = {
            after = lib.mkForce [ "sonarr-config.service" "seerr.service" ];
            requires = lib.mkForce [ "sonarr-config.service" "seerr.service" ];
            serviceConfig = {
              Restart = lib.mkOverride 90 "on-failure";
              RestartSec = lib.mkOverride 90 "10s";
              # ...and wait for seerr to actually answer before running.
              # `After=seerr.service` only means the node process launched;
              # Jellyseerr needs several more seconds before its HTTP API
              # accepts connections. The upstream start script curls
              # 127.0.0.1:5055 under `set -e`, so it exits 7 ("couldn't
              # connect") and fails the unit -- which fails
              # switch-to-configuration, which makes deploy-rs roll the whole
              # generation back. That has bitten every deploy that restarts
              # seerr: Aug 23, Sep 7, Sep 9 and Sep 20. The Restart= above
              # does recover it ~10s later, but only after the deploy is
              # already lost, so retrying is not enough on its own.
              # /api/v1/status is unauthenticated, so it needs no api key.
              ExecStartPre = "${pkgs.writeShellScript "wait-for-seerr" ''
                for _ in $(seq 1 60); do
                  if ${pkgs.curl}/bin/curl -sfo /dev/null --max-time 5 \
                    http://127.0.0.1:5055/api/v1/status; then
                    exit 0
                  fi
                  sleep 2
                done
                echo "seerr API still not answering after 120s" >&2
                exit 1
              ''}";
            };
          };

          # Nixflix sets Restart=on-failure but doesn't set RestartSec or
          # StartLimitBurst, so rapid restarts hit the systemd default rate
          # limit (5 failures / 10s) and the unit is permanently stopped.
          # Set sane restart throttling for all *arr services + seerr.
          #
          # The start-limit pair are the *unit*-level NixOS options on purpose:
          # systemd only reads StartLimitIntervalSec from [Unit]. Written
          # inside serviceConfig they land in [Service], where systemd rejects
          # the key outright -- "Unknown key 'StartLimitIntervalSec' in section
          # [Service], ignoring", logged for all five units on every
          # activation -- so the window silently stayed at the 10s default and
          # only StartLimitBurst took effect, through systemd's legacy
          # [Service] alias for it.
          # (An attrset literal, not lib.genAttrs: Nix merges the
          # `systemd.services.seerr-sonarr` definition above with this one only
          # because both are literals -- a function call here is an
          # "attribute 'systemd.services' already defined" error.)
          systemd.services = {
            sonarr = {
              startLimitIntervalSec = 30;
              startLimitBurst = 10;
              serviceConfig.RestartSec = lib.mkOverride 90 "10s";
            };
            radarr = {
              startLimitIntervalSec = 30;
              startLimitBurst = 10;
              serviceConfig.RestartSec = lib.mkOverride 90 "10s";
            };
            lidarr = {
              startLimitIntervalSec = 30;
              startLimitBurst = 10;
              serviceConfig.RestartSec = lib.mkOverride 90 "10s";
            };
            prowlarr = {
              startLimitIntervalSec = 30;
              startLimitBurst = 10;
              serviceConfig.RestartSec = lib.mkOverride 90 "10s";
            };
            seerr = {
              startLimitIntervalSec = 30;
              startLimitBurst = 10;
              serviceConfig.RestartSec = lib.mkOverride 90 "10s";
            };
          };

          # NVIDIA RTX 3060 Ti (Ampere, GA104) passed through to the VM ->
          # Jellyfin NVENC/NVDEC. Was Intel iGPU (i915 + VAAPI/iHD) before.
          services.xserver.videoDrivers = [ "nvidia" ];
          hardware.nvidia = {
            open = true; # Ampere is supported by the open kernel modules
            modesetting.enable = true;
            nvidiaSettings = false; # headless server, no GUI
            package = config.boot.kernelPackages.nvidiaPackages.stable;
          };
          hardware.graphics = {
            enable = true;
            extraPackages = with pkgs; [
              nvidia-vaapi-driver # optional VAAPI shim over NVDEC
            ];
          };
          users.users.jellyfin = {
            extraGroups = [
              "render"
              "video"
              "phonkd"
            ];
          };
          hardware.enableRedistributableFirmware = true;
        })
      ];
    };
}

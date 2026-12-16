{ inputs, self, ... }:

{
  flake.homeModules.shell =
    { pkgs, lib, config, options, ... }:
    {
      imports = [
        inputs.kubectl-aliases.homeManagerModules.default
        inputs.try-rs.homeModules.default
      ];
      home.sessionPath = [
        "$HOME/.local/bin"
      ];
      programs.try-rs = {
        enable = true;
      };
      # try-rs treats its zsh integration as set up only if this file exists
      # (it is what `try-rs --setup zsh` writes). The HM module sources a store
      # copy instead, so without it every `try-rs` asks to set it up again.
      xdg.configFile."try-rs/try-rs.zsh".text = ''
        # Marker only: home-manager's programs.try-rs loads the integration.
      '';
      programs.nix-your-shell.enable = true;
      programs.kubectl-aliases.enable = true;
      programs.zsh = {
        enable = true;

        shellAliases = {
          stealmusic = "yt-dlp -x --audio-format mp3 --embed-thumbnail --embed-metadata";
          k = lib.mkDefault "kubecolor";
          mystrom = "curl http://192.168.1.19/toggle";
          nix-shelly = "NIXPKGS_ALLOW_UNFREE=1 nix shell --impure";
          kn = "kubens";
          kgp = "kubectl get pods";
          kgpw = "watch kubectl get pods";
          zed = "zeditor";
        };
        siteFunctions = {
          cpp = ''
            cat "$1" | pbcopy
          '';
          clip = ''
            "$@" 2>&1 | tee /dev/tty | pbcopy
          '';
          clipp = ''
            tee /dev/tty | pbcopy
          '';
          kgi = ''
            kubectl get ingress "$@" -o custom-columns="NAME:.metadata.name,HOST:.spec.rules[*].host,PATH:.spec.rules[*].http.paths[*].path,BACKEND:.spec.rules[*].http.paths[*].backend.service.name"
          '';
          jj = ''
            if git rev-parse --is-inside-work-tree &>/dev/null; then
              local email name
              email=$(git config user.email 2>/dev/null)
              name=$(git config user.name 2>/dev/null)
              if [[ -n "$email" && -n "$name" ]]; then
                command jj --config "user.email=\"$email\"" --config "user.name=\"$name\"" "$@"
                return
              fi
            fi
            command jj "$@"
          '';
        };
        enableCompletion = true;
        completionInit = ''
          autoload -U compinit && compinit
          zstyle ':completion:*' menu select
        '';
        autosuggestion.enable = true;
        plugins = [
          {
            name = "fzf-tab";
            src = pkgs.zsh-fzf-tab;
            file = "share/fzf-tab/fzf-tab.plugin.zsh";
          }
        ];
        initContent = ''
          # Show Kubernetes context for an hour after use, in this shell only.
          autoload -Uz add-zsh-hook
          zmodload zsh/datetime
          typeset -gi _starship_kube_last_used=0
          unset STARSHIP_KUBE_RECENT

          _starship_kube_track() {
            # $2 expands aliases, including kubectl to a Nix store kubecolor path.
            local kube_command='(^|[;&|])[[:space:]]*((command|sudo|watch)[[:space:]]+)*([^[:space:];&|]*/)?(kubectl|kubecolor|kubectx|kubens|kgi)([[:space:]]|$)'
            if [[ $2 =~ $kube_command ]]; then
              _starship_kube_last_used=$EPOCHSECONDS
            fi
          }
          _starship_kube_visibility() {
            if (( _starship_kube_last_used > 0 && EPOCHSECONDS - _starship_kube_last_used < 3600 )); then
              export STARSHIP_KUBE_RECENT=1
            else
              unset STARSHIP_KUBE_RECENT
            fi
          }
          add-zsh-hook preexec _starship_kube_track
          add-zsh-hook precmd _starship_kube_visibility

          bindkey -e
          bindkey '^I' expand-or-complete
          bindkey '^K' fzf-tab-complete
          bindkey '^[[1;5C' forward-word
          bindkey '^[[1;5D' backward-word
          bindkey '^[[H' beginning-of-line
          bindkey '^[[F' end-of-line
        '';
        history = {
          size = 1000000;
          path = "${config.home.homeDirectory}/.zsh_history";
        };
      };
      programs.starship = {
        enable = true;
        enableZshIntegration = true;
        enableFishIntegration = true;
        presets = [ "nerd-font-symbols" ];
        settings = {
          kubernetes = {
            disabled = false;
            detect_env_vars = [ "STARSHIP_KUBE_RECENT" ];
          };
          git_branch = {
            style = "bold green";
          };
        };
      };
      programs.zoxide = {
        enable = true;
        enableZshIntegration = true;
        enableFishIntegration = true;
      };
      programs.kubecolor = {
        enable = true;
        enableZshIntegration = true;
        enableAlias = true;
      };
      home.packages = with pkgs; [
        nerd-fonts.symbols-only
        jq
        ffmpeg
        sshpass
        wget
        kubectl
        kubectx
        kubectl-view-secret
        kube-capacity
        kubernetes-helm
        clusterctl
        kubectx
        kconf
        kustomize
        kustomize-sops
        k9s
        stern
        tree
        minio-client
        yq
        sops
        prek
        curl
        fd
        ripgrep
        gh
        iftop
        ncdu
        gnused
        zsh-forgit
        (writeShellApplication {
          name = "slop-update";
          runtimeInputs = [
            python3
            gh
            fzf
          ];
          # Run from the writable checkout, as changes are made to its Nix files.
          text = ''
            exec python3 "''${NIXCONFIG_DIR:-$HOME/git/nixconfig}/scripts/update-app-pins.py" "$@"
          '';
        })
      ];
      # atuin only records history (with the directory each command ran in);
      # it has no UI of its own here -- see ctrl-d on fzf's Ctrl-R below.
      programs.atuin = {
        enable = true;
        flags = [
          "--disable-ctrl-r"
          "--disable-up-arrow"
        ];
        settings.update_check = false;
      };
      programs.fzf = {
        enable = true;
        enableZshIntegration = true;
        enableFishIntegration = false;
      }
      # Ctrl-R stays fzf's own widget over zsh history; ctrl-d swaps to
      # atuin's commands run in the current dir, pasting non-history lines
      # as-is. Only the dir view uses atuin: `atuin import zsh` can't date
      # NO_EXTENDED_HISTORY lines and scrambles their order. --reverse is
      # newest-first despite atuin's help. Quoting is per-element since HM
      # joins them into one env var that fzf word-splits. Guarded: android's
      # pinned home-manager predates historyWidget.
      // lib.optionalAttrs (options.programs.fzf ? historyWidget) {
        historyWidget.options = [
          "--header='ctrl-d: only this dir'"
          "--bind='ctrl-d:reload(atuin search --cmd-only --print0 --reverse --filter-mode directory)+change-prompt(dir> )'"
        ];
      }
      # HM master asserts fzf >= 0.73 for this; 26.05 ships 0.72 and nushell
      # is unused. Guarded on the option existing: the android host's pinned
      # home-manager (nixpkgs-android in flake.nix) predates it, where false
      # is already the behaviour.
      // lib.optionalAttrs (options.programs.fzf ? enableNushellIntegration) {
        enableNushellIntegration = false;
      };
      programs.btop = {
        enable = true;
      };
      programs.bat = {
        enable = true;
      };
      programs.eza = {
        enable = true;
        enableZshIntegration = true;
      };
    };
}

{ ... }:
{
  # dl.phonkd.net: browsable, hourly-refreshed index of the Garage `public`
  # bucket. See plans/dl-index.md.
  #
  # Garage has no anonymous S3 access and its website endpoint
  # (s3.phonkd.net) cannot list, so the listing signs with the `s3-browser`
  # key (R on `public` only). Viewers need nothing. Downloads never touch 206:
  # any request for an existing file is redirected to s3.phonkd.net/<key>.
  flake.nixosModules.homelab-dl-index =
    {
      config,
      pkgs,
      lib,
      noughtyLib,
      ...
    }:
    let
      port = 8090;
      mountPoint = "/srv/dl";
    in
    lib.mkMerge [
      # Routing, consumed by traefik on the reverse proxy.
      (lib.mkIf (noughtyLib.hostHasTag "reverse-proxy") {
        phonkds.modules.dl = {
          ip = "192.168.3.206";
          inherit port;
          traefik = {
            enable = true;
            domain = "dl.phonkd.net";
            ipfilter = false;
          };
        };
      })

      # Workload on 206-dev.
      (lib.mkIf (config.noughty.host.name == "206-dev") {
        sops.secrets."s3-browser-key-id" = { };
        sops.secrets."s3-browser-secret-key" = { };
        sops.templates."dl-index-rclone.conf".content = ''
          [garage]
          type = s3
          provider = Other
          access_key_id = ${config.sops.placeholder."s3-browser-key-id"}
          secret_access_key = ${config.sops.placeholder."s3-browser-secret-key"}
          endpoint = https://api.s3.w.phonkd.net
          region = us-east-1
          force_path_style = true
        '';

        # Listing only: Caddy stats entries but never opens files, because
        # every file request is redirected to the website endpoint. dir-cache-time
        # is the hourly refresh (S3 has no change polling). use-server-modtime
        # takes mtimes from the listing instead of one HEAD per object.
        system.fsPackages = [ pkgs.rclone ];
        fileSystems.${mountPoint} = {
          device = "garage:public";
          fsType = "rclone";
          options = [
            "nodev"
            "nosuid"
            "nofail"
            "_netdev"
            "x-systemd.automount"
            "allow_other"
            "args2env"
            "read_only"
            "use_server_modtime"
            "dir_cache_time=1h"
            "config=${config.sops.templates."dl-index-rclone.conf".path}"
            "cache_dir=/var/cache/rclone-dl"
          ];
        };

        services.caddy = {
          enable = true;
          virtualHosts."http://:${toString port}".extraConfig = ''
            root * ${mountPoint}
            @file file
            redir @file https://s3.phonkd.net{uri} 302
            file_server browse
          '';
        };

        networking.firewall.allowedTCPPorts = [ port ];
      })
    ];
}

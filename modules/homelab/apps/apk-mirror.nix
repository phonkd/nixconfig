{ inputs, ... }:
{
  flake.nixosModules.homelab-apk-mirror =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      package = pkgs.python3Packages.buildPythonApplication {
        pname = "morphe-apk-mirror";
        version = "0.1.0";
        pyproject = true;
        src = inputs.apkmirror;
        build-system = [ pkgs.python3Packages.setuptools ];
        dependencies = [ pkgs.python3Packages.boto3 ];
        makeWrapperArgs = [
          "--prefix"
          "PATH"
          ":"
          (lib.makeBinPath [
            pkgs.apkeep
            pkgs.aapt
            pkgs.apksigner
          ])
        ];
        doCheck = false;
      };
    in
    lib.mkIf (config.noughty.host.name == "206-dev") {
      systemd.services.apkmirror-sync = {
        description = "Synchronize Morphe YouTube APKs to Garage";
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        environment = {
          S3_BUCKET = "morphe-apks";
          S3_ENDPOINT_URL = "https://api.s3.w.phonkd.net";
          APKMIRROR_PUBLIC_BASE_URL = "https://morphe-apks.s3.w.phonkd.net";
          AWS_DEFAULT_REGION = "us-east-1";
        };
        serviceConfig = {
          Type = "oneshot";
          DynamicUser = true;
          PrivateTmp = true;
          NoNewPrivileges = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          EnvironmentFile = "/home/phonkd/.config/apkmirror/s3.env";
          ExecStart = "${package}/bin/apkmirror-sync";
        };
      };

      systemd.timers.apkmirror-sync = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "*-*-* 04:17:00";
          RandomizedDelaySec = "30m";
          Persistent = true;
        };
      };
    };
}

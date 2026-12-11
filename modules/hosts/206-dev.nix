{ self, ... }:
{
  flake.nixosModules."206-dev" =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      config = lib.mkIf (config.noughty.host.name == "206-dev") {
        label.labels = [ "vm" ];
        networking.hostName = "206-dev";
        networking.interfaces.ens18.ipv4.addresses = [
          {
            address = "192.168.3.206";
            prefixLength = 24;
          }
        ];
        security.sudo.wheelNeedsPassword = false;
        networking.networkmanager.dhcp = "internal";
        networking.firewall.allowedTCPPorts = [ 22 ];
        sops.age.keyFile = lib.mkForce null;
        environment.systemPackages = with pkgs; [
          gh
          git
          jq
          ripgrep
          tmux
        ];
      };
    };
}

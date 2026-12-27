{
  config,
  lib,
  ...
}: {
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "server";
    extraSetFlags = ["--ssh"];
  };

  networking.firewall = {
    # Always allow traffic from your Tailscale network
    trustedInterfaces = [config.services.tailscale.interfaceName];
    # Allow the Tailscale UDP port through the firewall
    allowedUDPPorts = [config.services.tailscale.port];
  };

  systemd.services.tailscaled.serviceConfig.Environment = lib.mkIf config.networking.nftables.enable [
    "TS_DEBUG_FIREWALL_MODE=nftables"
  ];
}

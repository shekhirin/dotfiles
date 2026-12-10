# Reolink camera on a USB Ethernet adapter (ASIX AX88179B) plugged straight into box.
# Nothing else is on that cable, so box runs the camera's network: it hands out its
# address over DHCP, NATs its traffic to the LAN and internet, and routes the tailnet
# to it as a Tailscale subnet router (approved by box-infra's tailnet policy). Home
# Assistant runs on the host network and reaches the camera directly.
let
  iface = "cam0";
  subnet = "192.168.50.0/24";
  gateway = "192.168.50.1";
in
{
  # Name the adapter by its MAC: its default name (enp15s0f4u2c2) comes from the USB
  # port, so moving it to another port would detach it from the profile and firewall.
  systemd.network.links."10-${iface}" = {
    matchConfig.MACAddress = "9c:69:d3:f6:52:4f";
    linkConfig.Name = iface;
  };

  networking = {
    # A static address rather than NetworkManager's "shared" mode: that mode adds its own
    # nftables rules rejecting every connection forwarded into the interface, which
    # would keep the tailnet from reaching the camera.
    networkmanager.ensureProfiles.profiles.camera = {
      connection = {
        id = "camera";
        type = "ethernet";
        interface-name = iface;
      };
      # Not 10.42.0.0/24, which k3s uses.
      ipv4 = {
        method = "manual";
        address1 = "${gateway}/24";
      };
      ipv6.method = "disabled";
    };

    # DHCP only. The rest of box stays closed to the camera; replies to connections
    # box opens to it pass as established traffic.
    firewall.interfaces.${iface}.allowedUDPPorts = [ 67 ];

    # The camera's own traffic to the LAN and internet.
    nat = {
      enable = true;
      internalInterfaces = [ iface ];
      externalInterface = "enp11s0";
    };
  };

  services.dnsmasq = {
    enable = true;
    # Only DHCP for the camera: box keeps its own resolver, and the camera is pointed
    # at the home router for DNS.
    resolveLocalQueries = false;
    settings = {
      port = 0;
      interface = iface;
      bind-dynamic = true;
      dhcp-range = "192.168.50.100,192.168.50.199,12h";
      # A fixed address, which Home Assistant and the tailnet route point at.
      dhcp-host = "ec:71:db:87:77:a2,192.168.50.107,camera";
      dhcp-option = [
        "option:router,${gateway}"
        "option:dns-server,192.168.1.1"
      ];
    };
  };

  # Reach the camera from the tailnet. Tailscale rewrites the source of forwarded
  # traffic to box's address, so the camera needs no route back.
  services.tailscale = {
    useRoutingFeatures = "server";
    extraSetFlags = [ "--advertise-routes=${subnet}" ];
  };
}

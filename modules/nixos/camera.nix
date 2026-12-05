# Reolink camera on a USB Ethernet adapter (ASIX AX88179B) plugged straight into box.
# Nothing else is on that cable, so box hands the camera an address over DHCP and
# shares its connection with it. Home Assistant runs on the host network and reaches
# the camera at its address on this subnet.
let
  iface = "cam0";
in
{
  # Name the adapter by its MAC: its default name (enp15s0f4u2c2) comes from the USB
  # port, so moving it to another port would detach it from the profile and firewall.
  systemd.network.links."10-${iface}" = {
    matchConfig.MACAddress = "9c:69:d3:f6:52:4f";
    linkConfig.Name = iface;
  };

  networking.networkmanager.ensureProfiles.profiles.camera = {
    connection = {
      id = "camera";
      type = "ethernet";
      interface-name = iface;
    };
    # Not NetworkManager's default sharing subnet, 10.42.0.0/24, which k3s uses.
    ipv4 = {
      method = "shared";
      address1 = "192.168.50.1/24";
    };
    ipv6.method = "disabled";
  };

  # DNS and DHCP from NetworkManager's dnsmasq. The rest of box stays closed to the
  # camera; replies to connections box opens to it pass as established traffic.
  networking.firewall.interfaces.${iface}.allowedUDPPorts = [
    53
    67
  ];
}

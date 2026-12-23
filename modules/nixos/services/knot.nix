{ config, inputs, ... }:

# Tangled knot: serves git for repositories at https://knot.shekhirin.com.
# The public HTTPS side comes in through a Cloudflare tunnel whose cloudflared
# runs on the host network in the cluster (box-infra: modules/knot), so the
# knot itself listens only on localhost. Its SSH server is reachable only over
# Tailscale, as box.taild6f5e0.ts.net:2222.
{
  imports = [ inputs.tangled.nixosModules.knot-rs ];

  services.tangled.knot-rs = {
    enable = true;
    environmentFile = config.sops.templates."knot.env".path;
    # The module would open 2222 on every interface; allow it on Tailscale only.
    openFirewall = false;
    settings = {
      server = {
        hostname = "knot.shekhirin.com";
        # alexey.tngl.sh
        admins = [ "did:plc:cakbqibo6767ctprlfja5bfj" ];
        listen_addr = "127.0.0.1:5555";
        ssh_listen_addr = "[::]:2222";
      };
      atproto.plc_directory = "https://plc.directory";
      contact.email = "github@shekhirin.com";
      # cloudflared reaches the knot from localhost and appends the client address.
      xrpc = {
        trusted_proxy_header = "x-forwarded-for";
        trusted_proxies = [
          "127.0.0.1"
          "::1"
        ];
      };
    };
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 2222 ];

  # Unseals the knot's signing keys. Without it the repositories stay readable
  # but the knot can't act for them, so the encrypted copy here is its backup.
  sops.secrets.knot-master-key = { };
  sops.templates."knot.env" = {
    content = ''
      KNOT_MASTER_KEY=${config.sops.placeholder.knot-master-key}
    '';
    restartUnits = [ "knot-rs.service" ];
  };
}

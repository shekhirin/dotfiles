{
  config,
  inputs,
  pkgs,
  ...
}:

# Tangled spindle: runs CI for repositories that pick https://spindle.shekhirin.com,
# each workflow in its own microVM. The public side comes in through a Cloudflare
# tunnel whose cloudflared runs on the host network in the cluster (box-infra:
# modules/spindle), so the spindle listens only on localhost.
{
  imports = [ inputs.tangled.nixosModules.spindle ];

  services.tangled.spindle = {
    enable = true;
    server = {
      hostname = "spindle.shekhirin.com";
      # alexey.tngl.sh
      owner = "did:plc:cakbqibo6767ctprlfja5bfj";
      listenAddr = "127.0.0.1:6555";
    };
    keyPath = config.sops.secrets.spindle-key.path;
    contact.email = "github@shekhirin.com";
    # Logs stay on disk under /var/log/spindle instead of S3.
    artifactStores.s3.bucket = "";
  };

  systemd.tmpfiles.rules = [
    "L+ /var/lib/spindle/images/nixos - - - - ${
      inputs.tangled.packages.${pkgs.stdenv.hostPlatform.system}.spindle-nixos-image
    }"
  ];

  # The EC P-256 key behind the spindle's did:web document.
  sops.secrets.spindle-key.restartUnits = [ "spindle.service" ];
}

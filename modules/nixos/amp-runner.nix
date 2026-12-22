{ inputs, pkgs, ... }:

let
  inherit (inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}) amp;
in
{
  # Amp runner, so Amp threads can run on this machine. The user has lingering
  # enabled, so it starts at boot without a login.
  systemd.user.services.amp-runner = {
    Unit.Description = "Amp runner (box)";
    Service = {
      WorkingDirectory = "%h/projects";
      ExecStart = "${amp}/bin/amp --no-tui --runner-id box --discover-dirs --dir %h/reth --dir %h/tempo";
      Restart = "on-failure";
      RestartSec = "5s";
    };
    Install.WantedBy = [ "default.target" ];
  };
}

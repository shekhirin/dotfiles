{
  config,
  inputs,
  pkgs,
  ...
}:

let
  inherit (inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}) amp;
  home = config.home.homeDirectory;
  user = config.home.username;
in
{
  # Amp runner, so Amp threads can run on this Mac. Starts at login and
  # restarts if it exits. Sign in once with `amp login` first.
  launchd.agents.amp-runner = {
    enable = true;
    config = {
      ProgramArguments = [
        "${amp}/bin/amp"
        "--no-tui"
        "--runner-id"
        "macbook"
        "--discover-dirs"
      ];
      WorkingDirectory = "${home}/projects";
      # launchd starts agents with a bare PATH; give threads the login shell's tools.
      EnvironmentVariables.PATH = builtins.concatStringsSep ":" [
        "${home}/.local/bin"
        "${home}/.nix-profile/bin"
        "/etc/profiles/per-user/${user}/bin"
        "/run/current-system/sw/bin"
        "/nix/var/nix/profiles/default/bin"
        "/opt/homebrew/bin"
        "/usr/local/bin"
        "/usr/bin"
        "/bin"
        "/usr/sbin"
        "/sbin"
      ];
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 10;
      StandardOutPath = "${home}/Library/Logs/amp-runner.log";
      StandardErrorPath = "${home}/Library/Logs/amp-runner.log";
    };
  };
}

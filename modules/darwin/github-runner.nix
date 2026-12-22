{ lib, pkgs, ... }:

# Self-hosted GitHub Actions runner as a launchd daemon under its own user,
# registered to the shekhirin-labs organization so every repository there can
# use it. nix-darwin's services.github-runners requires nix.enable, which
# Determinate Nix turns off, so this follows that module with the Determinate
# Nix profile.
#
# Put a fine-grained PAT, owned by shekhirin-labs with the organization
# permission "Self-hosted runners: read and write" and a lifetime of at most
# 366 days, in the token file:
#   sudo install -m 600 -o _github-runner /dev/stdin /var/lib/github-runners/token
let
  url = "https://github.com/shekhirin-labs";
  name = "shekhirin-macbook";
  user = "_github-runner";
  stateDir = "/var/lib/github-runners";
  runnerDir = "${stateDir}/${name}";
  workDir = "${stateDir}/_work";
  logDir = "/var/log/github-runners";
  tokenFile = "${stateDir}/token";

  configure = pkgs.writeShellApplication {
    name = "configure-github-runner";
    text = ''
      ${pkgs.github-runner}/bin/config.sh \
        --unattended \
        --disableupdate \
        --replace \
        --url ${lib.escapeShellArg url} \
        --name ${lib.escapeShellArg name} \
        --work ${lib.escapeShellArg workDir} \
        --pat "$(<${tokenFile})"
    '';
  };
in
{
  users = {
    users.${user} = {
      uid = 533;
      gid = 533;
      home = stateDir;
      shell = "/bin/bash";
      description = "GitHub Actions runner";
    };
    groups.${user} = {
      gid = 533;
      description = "GitHub Actions runner";
    };
    knownUsers = [ user ];
    knownGroups = [ user ];
  };

  system.activationScripts.launchd.text = lib.mkBefore ''
    mkdir -p -m 750 ${runnerDir} ${workDir} ${logDir}
    chown ${user}:${user} ${stateDir} ${runnerDir} ${workDir} ${logDir}
  '';

  launchd.daemons.github-runner = {
    environment = {
      HOME = stateDir;
      RUNNER_ROOT = runnerDir;
    };
    path = with pkgs; [
      bash
      coreutils
      git
      gnutar
      gzip
    ];
    script = ''
      export PATH="$PATH:/nix/var/nix/profiles/default/bin:/usr/bin:/bin:/usr/sbin:/sbin"
      [ -f ${runnerDir}/.runner ] || ${lib.getExe configure}
      exec ${pkgs.github-runner}/bin/Runner.Listener run --startuptype service
    '';
    serviceConfig = {
      UserName = user;
      GroupName = user;
      WorkingDirectory = runnerDir;
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 30;
      ProcessType = "Interactive";
      StandardOutPath = "${logDir}/${name}.log";
      StandardErrorPath = "${logDir}/${name}.log";
    };
  };
}

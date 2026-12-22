{ lib, pkgs, ... }:

# Self-hosted GitHub Actions runners as launchd daemons under their own user.
# nix-darwin's services.github-runners requires nix.enable, which Determinate
# Nix turns off, so this follows that module with the Determinate Nix profile.
#
# Personal accounts have no account-wide runners, so each repository gets its
# own runner. They share one fine-grained PAT with "Administration: read and
# write" on every repository below; put it in the token file:
#   sudo install -m 600 -o _github-runner /dev/stdin /var/lib/github-runners/token
let
  owner = "shekhirin";
  repos = [
    "mata"
    "regular"
  ];
  name = "shekhirin-macbook";
  user = "_github-runner";
  stateDir = "/var/lib/github-runners";
  logDir = "/var/log/github-runners";
  tokenFile = "${stateDir}/token";

  runnerDir = repo: "${stateDir}/${repo}";
  workDir = repo: "${runnerDir repo}/_work";

  configure =
    repo:
    pkgs.writeShellApplication {
      name = "configure-github-runner-${repo}";
      text = ''
        ${pkgs.github-runner}/bin/config.sh \
          --unattended \
          --disableupdate \
          --replace \
          --url https://github.com/${owner}/${repo} \
          --name ${name} \
          --work ${workDir repo} \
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

  system.activationScripts.launchd.text = lib.mkBefore (
    lib.concatMapStrings (repo: ''
      mkdir -p -m 750 ${workDir repo}
      chown ${user}:${user} ${runnerDir repo} ${workDir repo}
    '') repos
    + ''
      mkdir -p -m 750 ${logDir}
      chown ${user}:${user} ${stateDir} ${logDir}
    ''
  );

  launchd.daemons = lib.listToAttrs (
    map (repo: {
      name = "github-runner-${repo}";
      value = {
        environment = {
          HOME = stateDir;
          RUNNER_ROOT = runnerDir repo;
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
          [ -f ${runnerDir repo}/.runner ] || ${lib.getExe (configure repo)}
          exec ${pkgs.github-runner}/bin/Runner.Listener run --startuptype service
        '';
        serviceConfig = {
          UserName = user;
          GroupName = user;
          WorkingDirectory = runnerDir repo;
          RunAtLoad = true;
          KeepAlive = true;
          ThrottleInterval = 30;
          ProcessType = "Interactive";
          StandardOutPath = "${logDir}/${repo}.log";
          StandardErrorPath = "${logDir}/${repo}.log";
        };
      };
    }) repos
  );
}

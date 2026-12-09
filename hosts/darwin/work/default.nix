{
  inputs,
  lib,
  pkgs,
  llm-agents,
  ...
}:

let
  user = "shekhirin";
  tailscalePackage = pkgs.tailscale-gui;
in
{
  imports = [
    ../../../modules/shared
    ../../../modules/darwin/determinate-nix.nix
    ../../../modules/darwin/fonts.nix
  ];

  _module.args = { inherit user; };

  ## Core system
  nixpkgs.hostPlatform = "aarch64-darwin";
  networking.hostName = "shekhirin-tempo";
  system = {
    stateVersion = 6;
    primaryUser = user;
    activationScripts.applications.text = lib.mkAfter ''
      install -o root -g wheel -m0555 -d "/Applications/Tailscale.app"
      rsyncFlags=(
        --checksum
        --copy-unsafe-links
        --archive
        --delete
        --chmod=-w
        --no-group
        --no-owner
      )
      ${lib.getExe pkgs.rsync} "''${rsyncFlags[@]}" \
        ${tailscalePackage}/Applications/Tailscale.app/ /Applications/Tailscale.app
    '';
    defaults = {
      NSGlobalDomain = {
        ApplePressAndHoldEnabled = false;
        KeyRepeat = 2; # delay between repeats, in 15 ms units → 30 ms
        InitialKeyRepeat = 15; # delay before repeating starts → 225 ms
      };
      screencapture.location = "~/Pictures/Screenshots";
      dock.autohide = true;
    };
  };

  ## Nix settings
  nix.enable = false;

  # The GUI provides its own System Extension and must be installed in /Applications.
  services.tailscale.enable = lib.mkForce false;

  ## Launchd limits
  launchd = {
    daemons.ulimit-maxfiles = {
      command = "/bin/launchctl limit maxfiles 128000 524288";
      serviceConfig = {
        RunAtLoad = true;
      };
    };

    user.agents.ulimit-maxfiles = {
      command = "/bin/launchctl limit maxfiles 128000 524288";
      serviceConfig = {
        RunAtLoad = true;
      };
    };
  };

  ## Users
  environment.shells = [ pkgs.fish ];
  users.knownUsers = [ user ];
  users.users.${user} = {
    uid = 501;
    home = "/Users/${user}";
    shell = pkgs.fish;
  };

  ## Touch‑ID sudo
  security.pam.services.sudo_local.touchIdAuth = true;

  ## Dock configuration
  local.dock = {
    enable = true;
    username = user;
    entries = [
      { path = "/Applications/Google Chrome.app"; }
      { path = "/Applications/Notion Calendar.app"; }
      { path = "/Applications/Signal.app"; }
      { path = "/Applications/Slack.app"; }
      { path = "/Applications/Telegram.app"; }
      { path = "/Applications/Spotify.app"; }
      { path = "/Applications/Linear.app"; }
      { path = "/Applications/Pyramid.app"; }
      { path = "/Applications/Rex.app"; }
      { path = "/System/Applications/System Settings.app"; }
    ];
  };

  home-manager = {
    extraSpecialArgs = {
      inherit inputs llm-agents;
    };
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
    users.shekhirin = {
      imports = [
        ../../../modules/shared/home.nix
        ../../../modules/darwin
        ./home.nix
      ];

      home.stateVersion = "25.05";
    };
  };
}

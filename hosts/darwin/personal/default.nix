{
  inputs,
  pkgs,
  llm-agents,
  ...
}:

let
  user = "shekhirin";
  tuist = import ../../../modules/darwin/tuist.nix { inherit pkgs; };
in
{
  imports = [
    ../../../modules/shared
    ../../../modules/darwin/determinate-nix.nix
    ../../../modules/darwin/fonts.nix
    ../../../modules/darwin/github-runner.nix
  ];

  _module.args = { inherit user; };
  ## Core system
  nixpkgs.hostPlatform = "aarch64-darwin";
  networking.hostName = "shekhirin";
  system = {
    stateVersion = 6;
    primaryUser = user;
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
  # Let Determinate Nix handle Nix configuration
  nix.enable = false;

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

  ## Touch-ID & remote Face ID sudo
  services.sudo-faceid.enable = true;
  security.pam.services.sudo_local.touchIdAuth = false;
  environment.etc."pam.d/sudo_local".text = ''
    # sudo_local: managed by nix-darwin (Face ID when AFK via Rex, Touch ID locally)
    auth       sufficient     ${
      inputs.sudo-faceid.packages.${pkgs.stdenv.hostPlatform.system}.default
    }/lib/pam/pam_faceid.so min_idle=5
    auth       sufficient     pam_tid.so
  '';

  ## Dock configuration
  local.dock = {
    enable = true;
    username = user;
    entries = [
      { path = "/Applications/Google Chrome.app"; }
      { path = "/System/Applications/Mail.app"; }
      { path = "/System/Applications/Calendar.app"; }
      { path = "/System/Applications/Messages.app"; }
      { path = "/Applications/Signal.app"; }
      { path = "/Applications/Telegram.app"; }
      { path = "/Applications/Spotify.app"; }
      { path = "/Applications/Rex.app"; }
      { path = "/Applications/Mata.app"; }
      { path = "/System/Applications/System Settings.app"; }
    ];
  };

  home-manager = {
    # Allow shared modules to access flake inputs
    extraSpecialArgs = {
      inherit inputs llm-agents;
    };
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
    users.shekhirin = {
      home = {
        packages = [
          inputs.asc.packages.${pkgs.system}.default
          llm-agents.packages.${pkgs.system}.antigravity-cli
          tuist
        ];
        file.".local/bin/tuist".source = "${tuist}/bin/tuist";
        stateVersion = "25.05";
      };
      imports = [
        # Shared home-manager configuration (packages and programs)
        ../../../modules/shared/home.nix
        # Darwin-specific configuration
        ../../../modules/darwin
        ../../../modules/darwin/amp-runner.nix
      ];
    };
  };
}

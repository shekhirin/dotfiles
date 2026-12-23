{
  description = "Alexey's multi-machine configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # Darwin support
    nix-darwin = {
      url = "github:LnL7/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Home Manager
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Shared utilities
    flake-parts.url = "github:hercules-ci/flake-parts";

    # Secret management
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # macOS-specific
    dock-module = {
      url = "github:dustinlyons/nixos-config";
      flake = false;
    };

    # AeroSpace custom fork with tabs support
    aerospace-flake = {
      url = "github:shekhirin/AeroSpace/release";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # LLM coding agents (daily updated)
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Nanocode CLI
    nanocode = {
      url = "github:nanocodexyz/nanocode";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Official prebuilt Rex package (no stable release yet)
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Rust Nix client; its classic mode stands in for nix, nix-build, ...
    # Not following nixpkgs, so its builds come from cache.numtide.com.
    iets.url = "github:numtide/iets";

    # Tangled: the knot that serves git on the box, and the tangled CLI.
    # Not following nixpkgs, so it builds against the nixpkgs Tangled tests with.
    tangled.url = "git+https://tangled.org/did:plc:j5hmlfdrwkvtxm7cjmu7j2is";

    asc = {
      url = "github:rorkai/App-Store-Connect-CLI";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
    };

    boxctl-src = {
      url = "git+ssh://git@github.com/tempoxyz/boxctl";
      flake = false;
    };

    # pyrex, Pyramid threads as Rex tabs
    pyrex = {
      url = "git+ssh://git@github.com/tempoxyz/pyrex";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Remote macOS sudo approval via iPhone Face ID
    sudo-faceid = {
      url = "git+ssh://git@github.com/shekhirin/sudo-faceid";
      inputs.nixpkgs.follows = "nixpkgs";
    };

  };

  outputs =
    inputs@{
      self,
      nixpkgs,
      nix-darwin,
      home-manager,
      sops-nix,
      dock-module,
      aerospace-flake,
      llm-agents,
      ...
    }:
    let
      # Give each host the same inputs that `just update` refreshes for it.
      sharedInputs = {
        inherit (inputs)
          nixpkgs
          home-manager
          iets
          llm-agents
          nanocode
          tangled
          ;
      };
      darwinInputs = sharedInputs // {
        inherit (inputs) nix-darwin dock-module aerospace-flake;
      };
      ascInputs = { inherit (inputs) asc flake-parts; };
      hostInputs = {
        personal = darwinInputs // ascInputs // { inherit (inputs) sudo-faceid; };
        work = darwinInputs // {
          inherit (inputs) boxctl-src pyrex;
        };
        box = sharedInputs // ascInputs // { inherit (inputs) sops-nix rex; };
      };

      # System-specific package sets
      darwinPkgs = import nixpkgs {
        system = "aarch64-darwin";
        overlays = [
          (final: prev: {
            inherit (aerospace-flake.packages.aarch64-darwin) aerospace;
          })
        ];
        config.allowUnfree = true;
      };

      boxPkgs = import nixpkgs {
        system = "x86_64-linux";
        config.allowUnfree = true;
      };
    in
    {
      updateInputs = builtins.mapAttrs (_: builtins.attrNames) hostInputs;

      # macOS configuration (personal)
      darwinConfigurations.personal = nix-darwin.lib.darwinSystem {
        system = "aarch64-darwin";
        pkgs = darwinPkgs;
        specialArgs = {
          inputs = hostInputs.personal;
          inherit dock-module llm-agents;
        };

        modules = [
          ./hosts/darwin/personal/default.nix

          # Dock configuration
          "${dock-module}/modules/darwin/dock"

          # Home-Manager
          home-manager.darwinModules.home-manager

          # Remote Face ID sudo daemon
          inputs.sudo-faceid.darwinModules.default

          # Set system revision
          {
            system.configurationRevision = self.rev or self.dirtyRev or null;
          }
        ];
      };

      # macOS configuration (work)
      darwinConfigurations.work = nix-darwin.lib.darwinSystem {
        system = "aarch64-darwin";
        pkgs = darwinPkgs;
        specialArgs = {
          inputs = hostInputs.work;
          inherit dock-module llm-agents;
        };

        modules = [
          ./hosts/darwin/work/default.nix

          # Dock configuration
          "${dock-module}/modules/darwin/dock"

          # Home-Manager
          home-manager.darwinModules.home-manager

          # Set system revision
          {
            system.configurationRevision = self.rev or self.dirtyRev or null;
          }
        ];
      };

      # NixOS configuration for the box
      nixosConfigurations.box = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        pkgs = boxPkgs;
        specialArgs.inputs = hostInputs.box;

        modules = [
          ./hosts/nixos/default.nix
          sops-nix.nixosModules.sops
          # Pass inputs to Home Manager in NixOS as well
          (_: {
            home-manager.extraSpecialArgs.inputs = hostInputs.box;
          })
        ];
      };

      # Repository tools, without host overlays or private machine dependencies.
      devShells.x86_64-linux.default =
        let
          pkgs = import nixpkgs { system = "x86_64-linux"; };
        in
        pkgs.mkShellNoCC {
          packages = with pkgs; [
            nix
            inputs.iets.packages.x86_64-linux.default
            jujutsu
            just
            nixfmt-tree
            statix
            shellcheck
          ];
        };

      # Formatters for each system
      formatter = {
        aarch64-darwin = darwinPkgs.nixfmt-tree;
        x86_64-linux = (import nixpkgs { system = "x86_64-linux"; }).nixfmt-tree;
      };

      # Checks for each system
      checks = {
        aarch64-darwin = {
          fmt = darwinPkgs.runCommand "fmt-check" { } ''
            export HOME=$TMPDIR
            ${darwinPkgs.lib.getExe self.formatter.aarch64-darwin} --ci ${./.}
            touch $out
          '';
          statix = darwinPkgs.runCommand "statix-check" { } ''
            ${darwinPkgs.lib.getExe darwinPkgs.statix} check ${./.}
            touch $out
          '';
        };
        x86_64-linux = {
          fmt = boxPkgs.runCommand "fmt-check" { } ''
            export HOME=$TMPDIR
            ${boxPkgs.lib.getExe self.formatter.x86_64-linux} --ci ${./.}
            touch $out
          '';
          statix = boxPkgs.runCommand "statix-check" { } ''
            ${boxPkgs.lib.getExe boxPkgs.statix} check ${./.}
            touch $out
          '';
        };
      };
    };
}

{
  lib,
  pkgs,
  inputs,
  ...
}:

let
  pyrex = inputs.pyrex.packages.${pkgs.stdenv.hostPlatform.system}.pyrex;
  inherit (inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}) terminal-browser;
  # Rex's CLI ships with its server rather than on the PATH.
  rexBinDir = "$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS";
in
{
  programs.git.settings.user.email = lib.mkForce "alexey@tempo.xyz";
  programs.jujutsu.settings.user.email = lib.mkForce "alexey@tempo.xyz";

  home = {
    file.".ideavimrc".text = ''
      set scrolloff=5
      set clipboard+=unnamed
    '';

    packages = [
      (pkgs.callPackage ../../../modules/darwin/boxctl.nix { src = inputs.boxctl-src; })
      pyrex
      terminal-browser
    ];
  };

  # Rex's config, with pyrex's actions loaded from this build as `pyrex setup` would write them. Keys recorded in Rex's
  # Settings stay in the app and win over these.
  xdg.configFile."rex/init.lua" = {
    force = true;
    text = ''
      local pyrex = function() end
      do
        local printed, err = rex.exec{ "${lib.getExe pyrex}", "rex-lua" }
        if printed and printed.ok then
          pyrex = loadstring(printed.stdout, "=pyrex.lua")()
        else
          rex.log("warn", "pyrex rex-lua failed: " .. tostring(printed and printed.stderr or err))
        end
      end
      pyrex{}

      -- In a pyrex session, a new thread's tab; anywhere else, a plain tab.
      rex.bind("cmd+t", "pyrex_new_tab")
    '';
    onChange = ''
      if [ -x "${rexBinDir}/rex" ]; then
        run "${rexBinDir}/rex" config reload || warnEcho "rex config reload failed: reload Rex's config"
      fi
    '';
  };
}

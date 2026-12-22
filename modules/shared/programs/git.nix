{ lib, pkgs, ... }:

{
  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "Alexey Shekhirin";
        email = "github@shekhirin.com";
      };
      core = {
        editor = "vim";
      };
      url =
        if pkgs.stdenv.hostPlatform.isDarwin then
          { "git@github.com:".insteadOf = "https://github.com/"; }
        else
          {
            "https://github.com/".insteadOf = [
              "git@github.com:"
              "ssh://git@github.com/"
            ];
          };
      credential."https://github.com".helper = lib.mkIf pkgs.stdenv.hostPlatform.isLinux [
        "" # Reset inherited helpers before using gh.
        "!${lib.getExe pkgs.gh} auth git-credential"
      ];
    };
  };
}

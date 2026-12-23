{
  lib,
  pkgs,
  inputs,
  ...
}:

let
  tangled = inputs.tangled.packages.${pkgs.stdenv.hostPlatform.system}.cli;
in
{
  home.packages = [ tangled ];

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
      url = {
        # The box's knot takes SSH only over Tailscale; knot.shekhirin.com is Cloudflare.
        "ssh://git@box.taild6f5e0.ts.net:2222/".insteadOf = "git@knot.shekhirin.com:";
      }
      // (
        if pkgs.stdenv.hostPlatform.isDarwin then
          { "git@github.com:".insteadOf = "https://github.com/"; }
        else
          {
            "https://github.com/".insteadOf = [
              "git@github.com:"
              "ssh://git@github.com/"
            ];
          }
      );
      credential = {
        "https://github.com".helper = lib.mkIf pkgs.stdenv.hostPlatform.isLinux [
          "" # Reset inherited helpers before using gh.
          "!${lib.getExe pkgs.gh} auth git-credential"
        ];
        # HTTPS pushes to the knot carry a short-lived token from the account
        # `tangled auth login` signed in to.
        "https://knot.shekhirin.com".helper = [
          ""
          "!${tangled}/bin/tangled git credential"
        ];
      };
    };
  };
}

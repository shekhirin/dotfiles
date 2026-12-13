{
  buildGo127Module,
  installShellFiles,
  src,
}:

buildGo127Module {
  pname = "boxctl";
  version = "0-unstable-${builtins.substring 0 7 src.rev}";

  inherit src;
  vendorHash = "sha256-fTkZQHtQWaLajnokqHDeF11Y/FJvFrmd3P+t2y2tmzU=";
  subPackages = [ "cmd/boxctl" ];
  ldflags = [
    "-s"
    "-w"
  ];

  nativeBuildInputs = [ installShellFiles ];

  postInstall = ''
    installShellCompletion --cmd boxctl --fish <($out/bin/boxctl completion fish)
  '';

  meta.mainProgram = "boxctl";
}

# The liton the box runs: ../liton-build.nix's build of liton's master,
# packed by liton-box and already in the Nix store by its hash before a
# switch, so the URL is never fetched. A prototyping stopgap; a release
# goes back to liton's own package, and this file and liton-build.nix go.
{ stdenvNoCC, fetchurl }:
let
  build = import ../liton-build.nix;
  short = builtins.substring 0 7 build.rev;
in
stdenvNoCC.mkDerivation {
  pname = "liton";
  version = "master-${short}";
  src = fetchurl {
    name = "liton-${short}.tar.gz";
    url = "https://liton.invalid/liton-${short}.tar.gz";
    inherit (build) hash;
  };
  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;
  installPhase = ''
    mkdir -p "$out"
    cp -r bin share "$out"
  '';
  meta.mainProgram = "liton";
}

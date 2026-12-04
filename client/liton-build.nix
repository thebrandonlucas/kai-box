# The liton the box runs (pkgs/liton.nix): a build of liton's master, packed
# by liton-box from the preview's, rather than a release. Its archive must be
# in the Nix store of whoever builds the box, by this hash, before a build:
# nothing fetches it. A prototyping stopgap; a release goes back to
# Input("liton", "github:thebrandonlucas/liton/vX.Y.Z") and drops this file.
{ rev = "f8895f0a7c16393d656ed8f95eb327811fe1cc2b"; hash = "sha256-vn4GbzXLJJQRLzqCwRBapVKN6vG4lT0Ac0s92rok4/4="; }

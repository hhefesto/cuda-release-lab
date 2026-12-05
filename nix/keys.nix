# the lab's keys: no secret, the lab's own and only for it (the lab is VMs
# with no route out); lab-cache-1 signs what the cache serves
{ pkgs }:
pkgs.runCommand "lab-keys"
  {
    nativeBuildInputs = [
      pkgs.nix
      pkgs.openssh
    ];
  }
  ''
    mkdir -p $out
    export NIX_STATE_DIR=$TMPDIR/state
    nix-store --generate-binary-cache-key lab-cache-1 $out/cache.secret $out/cache.public
    nix-store --generate-binary-cache-key someone-else-1 $out/other.secret $out/other.public
    ssh-keygen -q -t ed25519 -N "" -C lab-ci -f $out/ci
  ''

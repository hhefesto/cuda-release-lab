# What a builder builds, evaluated on the builder itself: the toolkit and the
# sample of one release, from the pins the watcher pushed to forge, with the
# tarballs fetched from the lab's redist. The lab's flake evaluates the same
# file, so the host and the builders agree on every derivation.
#
#   nix-instantiate build.nix --arg nixpkgs <nixpkgs> --arg pins <forge>/pins/13.5.0.nix -A toolkit
{
  nixpkgs,
  pins ? null,
  mirror ? "http://redist",
}:
let
  pkgs = import nixpkgs {
    system = "x86_64-linux";
    # CUDA is unfree: allowed for the lab's toolkit by name, nothing else
    config.allowUnfreePredicate = p: builtins.elem (pkgs.lib.getName p) [ "cuda-lab-toolkit" ];
  };
  toolkit = pkgs.callPackage ./toolkit.nix {
    pins = import pins;
    inherit mirror;
  };
in
{
  inherit toolkit;
  sample = pkgs.callPackage ./sample.nix { inherit toolkit; };
  # an output that differs on every build: the reproducibility drill
  nondet = pkgs.runCommand "lab-nondet" { } ''
    echo "built at $(date +%s%N) on $(cat /proc/sys/kernel/random/boot_id)" > $out
  '';
}

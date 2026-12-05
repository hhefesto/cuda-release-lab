# A CUDA toolkit from one release's pins (pins/X.Y.Z.nix, written by
# `crl pins`): NVIDIA's linux-x86_64 tarballs, each fixed by the sha256 its
# manifest gives, unpacked into one tree (the layout nvcc.profile expects),
# their ELF files patched to the Nix store, nvcc wrapped with its host
# compiler. libcuda.so.1 comes from the machine's driver at run time, so it
# is the one library allowed to be missing.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  zlib,
  pins,
  # where the tarballs are fetched from: NVIDIA's site by default; the lab's
  # `redist` VM serves the same files, which the hash pins either way
  mirror ? "https://developer.download.nvidia.com/compute/cuda/redist",
}:
let
  srcs = lib.mapAttrs (
    name: p:
    fetchurl {
      url = "${mirror}/${p.path}";
      inherit (p) sha256;
    }
  ) pins.packages;
in
stdenv.mkDerivation {
  pname = "cuda-lab-toolkit";
  version = pins.release;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [
    stdenv.cc.cc.lib
    zlib
  ];
  autoPatchelfIgnoreMissingDeps = [ "libcuda.so.1" ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    ${lib.concatMapStringsSep "\n" (s: "tar -xJf ${s} --strip-components=1 -C $out") (
      lib.attrValues srcs
    )}
    rm -rf $out/LICENSE $out/*.txt $out/share/doc 2>/dev/null || true
    # cccl's headers sit in include/cccl; nvcc.profile already looks there.
    # It links from lib64, where NVIDIA's installer puts the libraries.
    ln -s lib $out/lib64
    test -e $out/bin/nvcc
    runHook postInstall
  '';

  postFixup = ''
    wrapProgram $out/bin/nvcc --prefix PATH : ${lib.makeBinPath [ stdenv.cc ]}
  '';

  passthru = {
    inherit pins srcs;
  };

  meta = {
    description = "CUDA ${pins.release} (nvcc, cudart, crt, nvvm, cccl, cuobjdump) from NVIDIA's redist tarballs";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
  };
}

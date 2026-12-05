# NVRTC (CUDA's runtime compiler) of one release, for the GPU stage only.
# The gated toolkit (pins/X.Y.Z.nix) stays as `crl pins` wrote it: this
# reads the same NVIDIA manifest (redist/redistrib_X.Y.Z.json), so its hash
# is NVIDIA's too. Bend's GPU runtime compiles its kernels with it, to SASS
# (nvrtcGetCUBIN), at the first run on a box.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  release,
  mirror ? "https://developer.download.nvidia.com/compute/cuda/redist",
}:
let
  manifest = lib.importJSON (../redist + "/redistrib_${release}.json");
  p = manifest.cuda_nvrtc;
  tar = p."linux-x86_64";
in
stdenv.mkDerivation {
  pname = "cuda-lab-nvrtc";
  version = p.version;
  src = fetchurl {
    url = "${mirror}/${tar.relative_path}";
    inherit (tar) sha256;
  };
  dontConfigure = true;
  dontBuild = true;
  dontStrip = true;
  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [ stdenv.cc.cc.lib ];
  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r include lib $out/
    test -e $out/include/nvrtc.h
    test -e $out/lib/libnvrtc.so
    runHook postInstall
  '';
  # libnvrtc dlopens libnvrtc-builtins at run time: from its own directory
  postFixup = ''
    for f in $out/lib/libnvrtc.so.*.*; do patchelf --add-rpath $out/lib "$f"; done
  '';
  passthru.release = release;
  meta = {
    description = "NVRTC ${p.version} (CUDA ${release}) from NVIDIA's redist tarball";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
  };
}

# The GPU stage's programs for one toolkit, built here (no GPU needed) and
# run on rented boxes by gpu/rent.sh:
#   bin/probe-sass   gpu/probe.cu with SASS for sm_75, 80, 86, 89 and no PTX
#   bin/probe-ptx    the same with PTX only (compute_75): the driver JITs it
#   bin/bang-gemm, bin/bang-glascan
#                    ana's GPU tests (Bend, emitted to C by ana's Bend),
#                    built with this toolkit's headers and NVRTC: the
#                    runtime compiles its kernels to SASS on the box
# libcuda.so.1 is the box's driver: linked against the stub, never run
# with it (the stub directory is kept out of the run path).
{
  lib,
  runCommand,
  clang,
  patchelf,
  removeReferencesTo,
  toolkit,
  nvrtc,
  bangC,
}:
let
  sass = lib.concatMapStringsSep " " (s: "-gencode arch=compute_${s},code=sm_${s}") [
    "75"
    "80"
    "86"
    "89"
  ];
in
runCommand "cuda-lab-gpu-${toolkit.version}"
  {
    nativeBuildInputs = [
      toolkit
      clang
      patchelf
      removeReferencesTo
    ];
    passthru = { inherit toolkit nvrtc; };
    # what a box needs is the programs and NVRTC, not the 0.7 GB toolkit
    disallowedReferences = [ toolkit ];
  }
  ''
    mkdir -p $out/bin
    cd $TMPDIR
    nvcc ${sass} -DVARIANT='"sass"' -o probe-sass ${../gpu/probe.cu}
    nvcc -gencode arch=compute_75,code=compute_75 -DVARIANT='"ptx"' -o probe-ptx ${../gpu/probe.cu}
    # what each carries: the sass one no PTX, the ptx one no SASS
    cuobjdump --list-elf probe-sass | tee elf-sass.txt
    cuobjdump --list-ptx probe-sass | tee ptx-sass.txt || true
    cuobjdump --list-elf probe-ptx | tee elf-ptx.txt || true
    cuobjdump --list-ptx probe-ptx | tee ptx-ptx.txt
    for s in 75 80 86 89; do grep -q "sm_$s\.cubin" elf-sass.txt; done
    if grep -q 'PTX file' ptx-sass.txt; then echo 'probe-sass carries PTX'; exit 1; fi
    if grep -q 'ELF file' elf-ptx.txt; then echo 'probe-ptx carries SASS'; exit 1; fi
    grep -q 'sm_75\.ptx' ptx-ptx.txt
    for t in gemm glascan; do
      clang -DBEND_CUDA=1 -DBEND_NO_SRC -std=c11 -O2 \
        -I${toolkit}/include -I${nvrtc}/include \
        ${bangC}/t-$t.c -o bang-$t \
        -L${toolkit}/lib/stubs -L${nvrtc}/lib \
        -lpthread -lm -ldl -lcuda -lnvrtc
    done
    for b in probe-sass probe-ptx bang-gemm bang-glascan; do
      # keep the stub's directory out: the box's driver must be the one loaded
      rp=$(patchelf --print-rpath $b | tr : '\n' | grep -v '/stubs$' | paste -sd: -)
      patchelf --set-rpath "$rp" $b
      patchelf --shrink-rpath $b
      if patchelf --print-rpath $b | grep -q stubs; then exit 1; fi
      # nvlink writes its command line (-L toolkit) into each cubin: text only
      remove-references-to -t ${toolkit} $b
      cp $b $out/bin/
    done
    cp elf-*.txt ptx-*.txt $out/
    echo ${toolkit.version} > $out/release
  ''

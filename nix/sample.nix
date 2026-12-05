# The sample against one toolkit: nvcc compiles and links sample/hello.cu,
# the binary carries SASS for sm_90 (cuobjdump), and it starts.
{ runCommand, toolkit }:
runCommand "cuda-lab-sample-${toolkit.version}" { nativeBuildInputs = [ toolkit ]; } ''
  nvcc --version | tee nvcc.txt
  grep -q "release ${
    builtins.concatStringsSep "." (
      builtins.genList (i: builtins.elemAt (builtins.splitVersion toolkit.version) i) 2
    )
  }" nvcc.txt
  nvcc -arch=sm_90 -o hello ${../sample/hello.cu}
  cuobjdump --list-elf hello | tee elf.txt
  grep -q sm_90 elf.txt
  ./hello | tee run.txt
  mkdir -p $out/bin
  cp hello $out/bin/
  cp nvcc.txt elf.txt run.txt $out/
''

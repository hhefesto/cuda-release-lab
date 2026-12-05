# The lab's run, quoted for the deck. Written by deck/DrillsGen.bend from
# the run's result/: do not edit.

import Base

def when() -> String:
  "2026-12-05, commit 10a6770, 700 s under QEMU's emulation"

def cards.drills() -> String:
  "5 / 5"

def pins() -> String:
  "# Written by `crl pins` from NVIDIA's redistrib_13.5.0.json: do not edit.\n{\n  release = \"13.5.0\";\n  date = \"2026-11-04\";\n  packages = {\n    cccl = { version = \"13.3.5.0.6\"; path = \"cccl/linux-x86_64/cccl-linux-x86_64-13.3.5.0.6-archive.tar.xz\"; sha256 = \"5139f641e72df6b0c64ee9e68cabaeafa9a5e36a4b1f7d370a1dc0dac62dd72f\"; size = 1486800; };\n    cuda_crt = { version = \"13.5.37\"; path = \"cuda_crt/linux-x86_64/cuda_crt-linux-x86_64-13.5.37-archive.tar.xz\"; sha256 = \"0df5c0ca27392152f370751c82b27ff1ab67661e4810cfc7248e2e03479c9ae0\"; size = 109348; };\n    cuda_cudart = { version = \"13.5.37\"; path = \"cuda_cudart/linux-x86_64/cuda_cudart-linux-x86_64-13.5.37-archive.tar.xz\"; sha256 = \"26ca1b8963ce1b73e0e77113c711730545cacaaee7233c0526477d96d4c621fe\"; size = 1694180; };\n    cuda_cuobjdump = { version = \"13.5.37\"; path = \"cuda_cuobjdump/linux-x86_64/cuda_cuobjdump-linux-x86_64-13.5.37-archive.tar.xz\"; sha256 = \"cef2d02c05b3f6300ac8972ddb960feb899e614575476bf45dbbdf70c330d2ae\"; size = 245392; };\n… 2 lines cut …\n  };\n}"

def sample() -> String:
  "$ nvcc --version\n… 3 lines cut …\nCuda compilation tools, release 13.5, V13.5.37\nBuild cuda_13.5.r13.5/compiler.39125733_0\n$ nvcc -arch=sm_90 -o hello sample/hello.cu && cuobjdump --list-elf hello\nELF file    1: hello.1.sm_90.cubin\nELF file    2: hello.2.sm_90.cubin\n$ ./hello\ncudart 13050, driver 0, devices 0: CUDA driver version is insufficient for CUDA runtime version"

def release() -> String:
  "$ crl cycle /etc/lab/ci.conf    # on ci\ncrl: CUDA 13.5.0 is on redist; the channel has 13.4.3\nbumped  cccl 13.3.4.3.1 -> 13.3.5.0.6\nbumped  cuda_crt 13.4.92 -> 13.5.37\nbumped  cuda_cudart 13.4.92 -> 13.5.37\nbumped  cuda_cuobjdump 13.4.92 -> 13.5.37\nbumped  cuda_nvcc 13.4.92 -> 13.5.37\nbumped  libnvvm 13.4.92 -> 13.5.37\ncrl: building cuda-lab-toolkit-13.5.0 on build1 and build2 (each evaluates nix/build.nix with forge's pins)\ncrl: build1: nix: these 7 derivations will be built: ... lab-build: toolkit of 13.5.0: /nix/store/f58jwkib21fdc4xvk6hd16al55hs9wqd-cuda-lab-toolkit-13.5.0.drv\ncrl: build2: nix: these 7 derivations will be built: ... lab-build: toolkit of 13.5.0: /nix/store/f58jwkib21fdc4xvk6hd16al55hs9wqd-cuda-lab-toolkit-13.5.0.drv\ncrl: cuda-lab-toolkit-13.5.0: /nix/store/qhzhh8fxanfadvp1dyrylrf55ypypqz9-cuda-lab-toolkit-13.5.0\ncrl: NAR hashes: sha256:1pgy9b93lqkjy0ph006gkj89nkv74h4jwvr0mq0k8xjrhxb48xm6 (build1), sha256:1pgy9b93lqkjy0ph006gkj89nkv74h4jwvr0mq0k8xjrhxb48xm6 (build2)\ncrl: the sample on build1\ncrl: CUDA 13.5.37 on the clients' driver 580.95.05: minor version compatibility only: driver 580.95.05 is older than 620.70.06, CUDA 13.5's own; ship SASS for the GPU (newer PTX can't be JIT-compiled)\npass  manifest\npass  fetch cccl\npass  fetch cuda_crt\npass  fetch cuda_cudart\npass  fetch cuda_cuobjdump\npass  fetch cuda_nvcc\npass  fetch libnvvm\npass  sha256 cccl\npass  sha256 cuda_crt\npass  sha256 cuda_cudart\npass  sha256 cuda_cuobjdump\npass  sha256 cuda_nvcc\npass  sha256 libnvvm\npass  pins pushed to forge\npass  build cuda-lab-toolkit-13.5.0 on build1\npass  build cuda-lab-toolkit-13.5.0 on build2\npass  reproducible cuda-lab-toolkit-13.5.0\npass  nvcc compiles the sample (sm_90 SASS)\npass  driver 580.95.05: minor\npromote 13.5.0\npass  channel 13.5.0 on cache\n\n[exit 0, 181 s]"

def client() -> String:
  "$ crl client /etc/lab/client.conf    # on client\ncrl: the channel has CUDA 13.5.0 (nvcc 13.5.37); this driver is 580.95.05\nminor version compatibility only: driver 580.95.05 is older than 620.70.06, CUDA 13.5's own; ship SASS for the GPU (newer PTX can't be JIT-compiled)\ncrl: fetching /nix/store/qhzhh8fxanfadvp1dyrylrf55ypypqz9-cuda-lab-toolkit-13.5.0 from http://cache:5000 (signatures required)\npass  fetched, signed by a trusted key\npass  signer lab-cache-1 is trusted\npass  profile /nix/var/nix/profiles/cuda\npass  nvcc -arch=sm_90 hello.cu\nELF file    1: hello.1.sm_90.cubin\nELF file    2: hello.2.sm_90.cubin\ncudart 13050, driver 0, devices 0: CUDA driver version is insufficient for CUDA runtime version\n\n[exit 0, 45 s]"

def d1() -> String:
  "$ crl cycle /etc/lab/ci.conf    # on ci\ncrl: CUDA 13.5.0 is on redist; the channel has 13.4.3\nbumped  cccl 13.3.4.3.1 -> 13.3.5.0.6\nbumped  cuda_crt 13.4.92 -> 13.5.37\nbumped  cuda_cudart 13.4.92 -> 13.5.37\nbumped  cuda_cuobjdump 13.4.92 -> 13.5.37\nbumped  cuda_nvcc 13.4.92 -> 13.5.37\nbumped  libnvvm 13.4.92 -> 13.5.37\npass  manifest\npass  fetch cccl\npass  fetch cuda_crt\npass  fetch cuda_cudart\npass  fetch cuda_cuobjdump\npass  fetch cuda_nvcc\npass  fetch libnvvm\npass  sha256 cccl\nFAIL  sha256 cuda_crt: the manifest says 0df5c0ca27392152f370751c82b27ff1ab67661e4810cfc7248e2e03479c9ae0, the file is 392fb9b3af3ce7f421352e53dc32daeb61b4c73674755e979e59d68cc952462e\npass  sha256 cuda_cudart\npass  sha256 cuda_cuobjdump\npass  sha256 cuda_nvcc\npass  sha256 libnvvm\ncrl: the tarballs failed: nothing is built\nhold\n  sha256 cuda_crt: the manifest says 0df5c0ca27392152f370751c82b27ff1ab67661e4810cfc7248e2e03479c9ae0, the file is 392fb9b3af3ce7f421352e53dc32daeb61b4c73674755e979e59d68cc952462e\n\n[exit 1, 5 s]"

def d3() -> String:
  "$ crl client /etc/lab/client.conf 575.57.08    # on client\ncrl: the channel has CUDA 13.5.0 (nvcc 13.5.37); this driver is 575.57.08\nREFUSED: driver 575.57.08 is older than 580.65.06, the oldest that runs CUDA 13.x\n\n[exit 1, 0 s]"

def d4() -> String:
  "$ crl build /etc/lab/ci.conf lab-nondet - nondet    # on ci\ncrl: building lab-nondet on build1 and build2 (each evaluates nix/build.nix with forge's pins)\ncrl: build1: nix: this derivation will be built: ... \ncrl: build2: nix: this derivation will be built: ... \ncrl: lab-nondet: /nix/store/n99p5x8hi2j3md6a1snj2s91w10fgqpb-lab-nondet\ncrl: NAR hashes: sha256:0h1vqw1s9km63ia5zqfg48bjqyvrpqqh22scdmqpama9vvmiy98q (build1), sha256:0np2wajip97fiyimniw6xjbp74g51airdrnb9k7q3sq1nrz77r0f (build2)\npass  build lab-nondet on build1\npass  build lab-nondet on build2\nFAIL  reproducible lab-nondet: build1 gave sha256:0h1vqw1s9km63ia5zqfg48bjqyvrpqqh22scdmqpama9vvmiy98q, build2 gave sha256:0np2wajip97fiyimniw6xjbp74g51airdrnb9k7q3sq1nrz77r0f\n\n[exit 1, 15 s]"

def d5() -> String:
  "$ nix copy --from http://build2:5000 /nix/store/n99p5x8hi2j3md6a1snj2s91w10fgqpb-lab-nondet    # on client\ncopying 1 paths...\nerror: cannot add path '/nix/store/n99p5x8hi2j3md6a1snj2s91w10fgqpb-lab-nondet' because it lacks a signature by a trusted key\n\n[exit 1, 2 s]"

def d6() -> String:
  "$ crl back /etc/lab/ci.conf    # on ci\nrollback 13.4.3\npass  channel back to 13.4.3\n\n[exit 0, 5 s]\n\n$ crl client /etc/lab/client.conf    # on client\ncrl: the channel has CUDA 13.4.3 (nvcc 13.4.92); this driver is 580.95.05\nminor version compatibility only: driver 580.95.05 is older than 615.71.10, CUDA 13.4's own; ship SASS for the GPU (newer PTX can't be JIT-compiled)\ncrl: fetching /nix/store/1924h4ijqmjvs2nw4abyphh5vamhqmjj-cuda-lab-toolkit-13.4.3 from http://cache:5000 (signatures required)\n… 5 lines cut …\nELF file    2: hello.2.sm_90.cubin\ncudart 13040, driver 0, devices 0: CUDA driver version is insufficient for CUDA runtime version\n\n[exit 0, 22 s]"

def times() -> List<&2, List<&2, String>>:
  [
    ["boot", "7 VMs in 141 s"],
    ["01-release-13.4.3", "202 s"],
    ["02-client-13.4.3", "73 s"],
    ["d1-wrong-hash", "5 s"],
    ["03-release-13.5.0", "181 s"],
    ["04-client-13.5.0", "45 s"],
    ["05-nothing-new", "0 s"],
    ["d3-old-driver", "0 s"],
    ["d4-not-reproducible", "15 s"],
    ["d5-unsigned", "2 s"],
    ["d6-rollback", "5 s"],
    ["06-client-after-rollback", "22 s"],
    ["07-forge-log", "0 s"]
  ]


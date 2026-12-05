# The lab's run, quoted for the deck. Written by deck/DrillsGen.bend from
# the run's result/: do not edit.

import Base

def when() -> String:
  "2026-12-05, commit ea44842, 1239 s under QEMU's emulation"

def cards.drills() -> String:
  "8 / 8"

def pins() -> String:
  "# Written by `crl pins` from NVIDIA's redistrib_13.5.0.json: do not edit.\n{\n  release = \"13.5.0\";\n  date = \"2026-11-04\";\n  packages = {\n    cccl = { version = \"13.3.5.0.6\"; path = \"cccl/linux-x86_64/cccl-linux-x86_64-13.3.5.0.6-archive.tar.xz\"; sha256 = \"5139f641e72df6b0c64ee9e68cabaeafa9a5e36a4b1f7d370a1dc0dac62dd72f\"; size = 1486800; };\n    cuda_crt = { version = \"13.5.37\"; path = \"cuda_crt/linux-x86_64/cuda_crt-linux-x86_64-13.5.37-archive.tar.xz\"; sha256 = \"0df5c0ca27392152f370751c82b27ff1ab67661e4810cfc7248e2e03479c9ae0\"; size = 109348; };\n    cuda_cudart = { version = \"13.5.37\"; path = \"cuda_cudart/linux-x86_64/cuda_cudart-linux-x86_64-13.5.37-archive.tar.xz\"; sha256 = \"26ca1b8963ce1b73e0e77113c711730545cacaaee7233c0526477d96d4c621fe\"; size = 1694180; };\n    cuda_cuobjdump = { version = \"13.5.37\"; path = \"cuda_cuobjdump/linux-x86_64/cuda_cuobjdump-linux-x86_64-13.5.37-archive.tar.xz\"; sha256 = \"cef2d02c05b3f6300ac8972ddb960feb899e614575476bf45dbbdf70c330d2ae\"; size = 245392; };\n… 2 lines cut …\n  };\n}"

def sample() -> String:
  "$ nvcc --version\n… 3 lines cut …\nCuda compilation tools, release 13.5, V13.5.37\nBuild cuda_13.5.r13.5/compiler.39125733_0\n$ nvcc -arch=sm_90 -o hello sample/hello.cu && cuobjdump --list-elf hello\nELF file    1: hello.1.sm_90.cubin\nELF file    2: hello.2.sm_90.cubin\n$ ./hello\ncudart 13050, driver 0, devices 0: CUDA driver version is insufficient for CUDA runtime version"

def release() -> String:
  "$ crl cycle /etc/lab/ci.conf    # on ci\ncrl: CUDA 13.5.0 is on redist; the channel has 13.4.3\nbumped  cccl 13.3.4.3.1 -> 13.3.5.0.6\nbumped  cuda_crt 13.4.92 -> 13.5.37\nbumped  cuda_cudart 13.4.92 -> 13.5.37\nbumped  cuda_cuobjdump 13.4.92 -> 13.5.37\nbumped  cuda_nvcc 13.4.92 -> 13.5.37\nbumped  libnvvm 13.4.92 -> 13.5.37\ncrl: building cuda-lab-toolkit-13.5.0 on build1 and build2 (each evaluates nix/build.nix with forge's pins)\ncrl: build1: nix: these 7 derivations will be built: ... lab-build: toolkit of 13.5.0: /nix/store/f58jwkib21fdc4xvk6hd16al55hs9wqd-cuda-lab-toolkit-13.5.0.drv\ncrl: build2: nix: these 7 derivations will be built: ... lab-build: toolkit of 13.5.0: /nix/store/f58jwkib21fdc4xvk6hd16al55hs9wqd-cuda-lab-toolkit-13.5.0.drv\ncrl: cuda-lab-toolkit-13.5.0: /nix/store/qhzhh8fxanfadvp1dyrylrf55ypypqz9-cuda-lab-toolkit-13.5.0\ncrl: NAR hashes: sha256:1pgy9b93lqkjy0ph006gkj89nkv74h4jwvr0mq0k8xjrhxb48xm6 (build1), sha256:1pgy9b93lqkjy0ph006gkj89nkv74h4jwvr0mq0k8xjrhxb48xm6 (build2)\ncrl: the sample on build1\ncrl: CUDA 13.5.37 on the clients' driver 580.95.05: minor version compatibility only: driver 580.95.05 is older than 620.70.06, CUDA 13.5's own; ship SASS for the GPU (newer PTX can't be JIT-compiled)\npass  manifest\npass  fetch cccl\npass  fetch cuda_crt\npass  fetch cuda_cudart\npass  fetch cuda_cuobjdump\npass  fetch cuda_nvcc\npass  fetch libnvvm\npass  sha256 cccl\npass  sha256 cuda_crt\npass  sha256 cuda_cudart\npass  sha256 cuda_cuobjdump\npass  sha256 cuda_nvcc\npass  sha256 libnvvm\npass  pins pushed to forge\npass  build cuda-lab-toolkit-13.5.0 on build1\npass  build cuda-lab-toolkit-13.5.0 on build2\npass  reproducible cuda-lab-toolkit-13.5.0\npass  nvcc compiles the sample (sm_90 SASS)\npass  driver 580.95.05: minor\npromote 13.5.0\npass  channel 13.5.0 on cache\n\n[exit 0, 259 s]"

def client() -> String:
  "$ crl client /etc/lab/client.conf    # on client\ncrl: the channel has CUDA 13.5.0 (nvcc 13.5.37); this driver is 580.95.05\nminor version compatibility only: driver 580.95.05 is older than 620.70.06, CUDA 13.5's own; ship SASS for the GPU (newer PTX can't be JIT-compiled)\ncrl: fetching /nix/store/qhzhh8fxanfadvp1dyrylrf55ypypqz9-cuda-lab-toolkit-13.5.0 from http://cache:5000 (signatures required)\npass  fetched, signed by a trusted key\npass  signer lab-cache-1 is trusted\npass  profile /nix/var/nix/profiles/cuda\npass  nvcc -arch=sm_90 hello.cu\nELF file    1: hello.1.sm_90.cubin\nELF file    2: hello.2.sm_90.cubin\ncudart 13050, driver 0, devices 0: CUDA driver version is insufficient for CUDA runtime version\n\n[exit 0, 49 s]"

def d1() -> String:
  "$ crl cycle /etc/lab/ci.conf    # on ci\ncrl: CUDA 13.5.0 is on redist; the channel has 13.4.3\nbumped  cccl 13.3.4.3.1 -> 13.3.5.0.6\nbumped  cuda_crt 13.4.92 -> 13.5.37\nbumped  cuda_cudart 13.4.92 -> 13.5.37\nbumped  cuda_cuobjdump 13.4.92 -> 13.5.37\nbumped  cuda_nvcc 13.4.92 -> 13.5.37\nbumped  libnvvm 13.4.92 -> 13.5.37\npass  manifest\npass  fetch cccl\npass  fetch cuda_crt\npass  fetch cuda_cudart\npass  fetch cuda_cuobjdump\npass  fetch cuda_nvcc\npass  fetch libnvvm\npass  sha256 cccl\nFAIL  sha256 cuda_crt: the manifest says 0df5c0ca27392152f370751c82b27ff1ab67661e4810cfc7248e2e03479c9ae0, the file is 392fb9b3af3ce7f421352e53dc32daeb61b4c73674755e979e59d68cc952462e\npass  sha256 cuda_cudart\npass  sha256 cuda_cuobjdump\npass  sha256 cuda_nvcc\npass  sha256 libnvvm\ncrl: the tarballs failed: nothing is built\nhold\n  sha256 cuda_crt: the manifest says 0df5c0ca27392152f370751c82b27ff1ab67661e4810cfc7248e2e03479c9ae0, the file is 392fb9b3af3ce7f421352e53dc32daeb61b4c73674755e979e59d68cc952462e\n\n[exit 1, 8 s]"

def d3() -> String:
  "$ crl client /etc/lab/client.conf 575.57.08    # on client\ncrl: the channel has CUDA 13.5.0 (nvcc 13.5.37); this driver is 575.57.08\nREFUSED: driver 575.57.08 is older than 580.65.06, the oldest that runs CUDA 13.x\n\n[exit 1, 1 s]"

def d4() -> String:
  "$ crl build /etc/lab/ci.conf lab-nondet - nondet    # on ci\ncrl: building lab-nondet on build1 and build2 (each evaluates nix/build.nix with forge's pins)\ncrl: build1: nix: this derivation will be built: ... \ncrl: build2: nix: this derivation will be built: ... \ncrl: lab-nondet: /nix/store/n99p5x8hi2j3md6a1snj2s91w10fgqpb-lab-nondet\ncrl: NAR hashes: sha256:0sw68zlwg6n06gkhy8phj32bw838znmayzafs0h0fw1snv7q1q9j (build1), sha256:11404rijiwqlyx9wnj4dflhhqh2qfa00rjkg120km0m7bsp5drka (build2)\npass  build lab-nondet on build1\npass  build lab-nondet on build2\nFAIL  reproducible lab-nondet: build1 gave sha256:0sw68zlwg6n06gkhy8phj32bw838znmayzafs0h0fw1snv7q1q9j, build2 gave sha256:11404rijiwqlyx9wnj4dflhhqh2qfa00rjkg120km0m7bsp5drka\n\n[exit 1, 26 s]"

def d5() -> String:
  "$ nix copy --from http://build2:5000 /nix/store/n99p5x8hi2j3md6a1snj2s91w10fgqpb-lab-nondet    # on client\ncopying 1 paths...\nerror: cannot add path '/nix/store/n99p5x8hi2j3md6a1snj2s91w10fgqpb-lab-nondet' because it lacks a signature by a trusted key\n\n[exit 1, 3 s]"

def d6() -> String:
  "$ crl back /etc/lab/ci.conf    # on ci\nrollback 13.4.3\npass  channel back to 13.4.3\n\n[exit 0, 10 s]\n\n$ crl client /etc/lab/client.conf    # on client\ncrl: the channel has CUDA 13.4.3 (nvcc 13.4.92); this driver is 580.95.05\nminor version compatibility only: driver 580.95.05 is older than 615.71.10, CUDA 13.4's own; ship SASS for the GPU (newer PTX can't be JIT-compiled)\ncrl: fetching /nix/store/1924h4ijqmjvs2nw4abyphh5vamhqmjj-cuda-lab-toolkit-13.4.3 from http://cache:5000 (signatures required)\n… 5 lines cut …\nELF file    2: hello.2.sm_90.cubin\ncudart 13040, driver 0, devices 0: CUDA driver version is insufficient for CUDA runtime version\n\n[exit 0, 42 s]"

def backup() -> String:
  "$ crl backup /etc/lab/backup.conf    # on backup\ncrl: backing up cache:/var/www/channel forge:/srv/git/lab.git:git into /var/lib/restic\ncrl: no parent snapshot found, will read all files\npass  pull cache:/var/www/channel\npass  pull forge:/srv/git/lab.git\npass  repository /var/lib/restic\npass  restic backup\npass  restic restore latest into /var/lib/lab-backup/drill\npass  restore cache: every file the same as live (2 files)\npass  restore forge: every file the same as live (27 files)\npass  mirror sftp:root@monitor:/var/lib/restic-mirror ready\npass  copy to the mirror sftp:root@monitor:/var/lib/restic-mirror\ncrl: metrics in /var/lib/node-text/backup.prom\n\n[exit 0, 45 s]"

def backup.metrics() -> String:
  "$ lab-query lab_backup_last_success_timestamp_seconds; lab-query lab_backup_drill_ok; lab-query lab_channel_info    # on monitor\ncopy=mirror vm=backup  1796488009\ncopy=primary vm=backup  1796488009\nvm=backup  1\nnvcc=13.5.37 release=13.5.0 vm=cache  1\n\n[exit 0, 1 s]"

def d7() -> String:
  "$ crl restore /etc/lab/backup.conf cache    # on backup\ncrl: restoring cache:/var/www/channel from the newest snapshot\nFAIL  restore cache:/var/www/channel: it is still there: a restore never overwrites live (move it away first)\n\n[exit 1, 7 s]"

def d8() -> String:
  "$ rm -rf /var/lib/lab/check && git clone -q git://forge/lab.git /var/lib/lab/check    # on ci\nfatal: remote error: access denied or repository not exported: /lab.git\n\n[exit 128, 1 s]\n\n$ crl restore /etc/lab/backup.conf forge    # on backup\ncrl: restoring forge:/srv/git/lab.git:git from the newest snapshot\npass  restic restore latest (forge)\npass  copy back to forge:/srv/git/lab.git\npass  owner\npass  restore forge: every file the same as live (27 files)\n\n[exit 0, 18 s]\n\n$ rm -rf /var/lib/lab/check && git clone -q git://forge/lab.git /var/lib/lab/check && git -C /var/lib/lab/check log --format='%h %s' && crl cycle /etc/lab/ci.conf    # on ci\nfbaaf87 CUDA 13.5.0: pins from NVIDIA's redistrib_13.5.0.json\nb1a15e7 CUDA 13.4.3: pins from NVIDIA's redistrib_13.4.3.json\ncrl: nothing new on redist (newest 13.5.0, channel 13.5.0)\n\n[exit 0, 1 s]"

def d9() -> String:
  "$ lab-alerts    # on monitor\nWatchdog  active  since 16:11:31  always firing: alerting works\n\n[exit 0, 1 s]\n\n$ lab-alerts; lab-query 'probe_success'    # on monitor\nLabCacheDown  active  since 16:28:01  the binary cache (http://cache:5000/nix-cache-info) fails its probe\nWatchdog  active  since 16:11:31  always firing: alerting works\nmodule=http_2xx probe=redist  1\nmodule=http_2xx probe=channel  1\nmodule=http_2xx probe=cache  0\nmodule=tcp_connect probe=forge  1\n\n[exit 0, 1 s]\n\n$ lab-alerts; lab-query 'probe_success'    # on monitor\nWatchdog  active  since 16:11:31  always firing: alerting works\nmodule=http_2xx probe=redist  1\nmodule=http_2xx probe=channel  1\nmodule=http_2xx probe=cache  1\nmodule=tcp_connect probe=forge  1\n\n[exit 0, 1 s]"

def grafana() -> String:
  "$ curl -sf localhost:3000/api/health | jq -c .; curl -sf 'localhost:3000/api/search?type=dash-db' | jq -r '.[] | \"\\(.uid)  \\(.title)\"'; curl -sf localhost:3000/api/dashboards/uid/lab | jq -r '.dashboard.panels[] | \"panel  \\(.title)  \\(.targets[0].expr)\"'    # on monitor\n{\"database\":\"ok\",\"version\":\"13.3.1\",\"commit\":\"NA\"}\nlab  cuda-release-lab\npanel  VMs up  count(up{job=\"node\"} == 1)\npanel  Channel  lab_channel_info\npanel  Backup age  (time() - lab_backup_last_success_timestamp_seconds) / 3600\npanel  Restore drill  lab_backup_drill_ok\npanel  Probes  probe_success\npanel  Memory used  1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes\npanel  Alerts firing  ALERTS{alertstate=\"firing\"}\n\n[exit 0, 2 s]"

def metrics() -> String:
  "$ lab-query 'count(up{job=\"node\"} == 1)'; lab-query lab_channel_info; lab-query 'lab:probe_success:ratio_rate5m'; lab-query '(time() - lab_backup_last_success_timestamp_seconds) / 60'; lab-alerts    # on monitor\n  9\nnvcc=13.4.92 release=13.4.3 vm=cache  1\nmodule=http_2xx probe=redist  1\nmodule=http_2xx probe=channel  1\nmodule=http_2xx probe=cache  0.8666666666666667\nmodule=tcp_connect probe=forge  1\ncopy=mirror vm=backup  2.8672166665395102\ncopy=primary vm=backup  2.8672166665395102\nWatchdog  active  since 16:11:31  always firing: alerting works\n\n[exit 0, 1 s]"

def times() -> List<&2, List<&2, String>>:
  [
    ["boot", "9 VMs in 294 s"],
    ["01-release-13.4.3", "333 s"],
    ["02-client-13.4.3", "65 s"],
    ["d1-wrong-hash", "8 s"],
    ["03-release-13.5.0", "259 s"],
    ["04-client-13.5.0", "49 s"],
    ["05-nothing-new", "0 s"],
    ["b1-backup", "45 s"],
    ["b2-backup-metrics", "1 s"],
    ["d7-restore-refuses-live", "7 s"],
    ["08-forge-before", "1 s"],
    ["d8-forge-lost", "1 s"],
    ["r1-restore-forge", "18 s"],
    ["r2-forge-back", "1 s"],
    ["rto", "forge restored and serving again in 19 s"],
    ["m1-alerts-quiet", "1 s"],
    ["d9-cache-down", "1 s"],
    ["r3-cache-back", "1 s"],
    ["alert", "LabCacheDown fired 37 s after the cache stopped (for 30s), resolved 9 s after it came back"],
    ["m2-grafana", "2 s"],
    ["d3-old-driver", "1 s"],
    ["d4-not-reproducible", "26 s"],
    ["d5-unsigned", "3 s"],
    ["d6-rollback", "10 s"],
    ["06-client-after-rollback", "42 s"],
    ["07-forge-log", "1 s"],
    ["m3-metrics", "1 s"]
  ]


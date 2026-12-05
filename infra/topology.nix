# The lab: the one source of truth. flake.nix, nix/lab.nix and the deck read
# it. Every machine is a QEMU VM on olimpo, on one private network with no
# route out: nothing rented, no remote server (the owner, 2026-12-05: "no
# rented or remote server (all in a net of local VMs)").
{
  # the releases the lab carries, oldest first: NVIDIA's own manifests
  # (redist/redistrib_X.Y.Z.json), pinned by `crl pins` (pins/X.Y.Z.nix)
  releases = [
    "13.4.3"
    "13.5.0"
  ];

  # the packages of each release the lab builds: enough for nvcc to compile
  # and link a kernel, and to look inside the result
  packages = [
    "cccl"
    "cuda_crt"
    "cuda_cudart"
    "cuda_cuobjdump"
    "cuda_nvcc"
    "libnvvm"
  ];

  # the client's driver: CUDA's compatibility rules are checked against it
  # (spec/Release.bend, compat). An R580 driver runs every 13.x under minor
  # version compatibility only.
  clientDriver = "580.95.05";

  # the machines; `ram` in MiB. `state`: what on it is not rebuilt from the
  # repository (it must be backed up); `backup`: the copy of that state it
  # holds, and its role (nix/facts.nix reads these; spec/Ops.bend's rules
  # check them: no copy on a machine whose state it keeps, no two copies on
  # one machine, a primary and a mirror)
  vms = {
    redist = {
      role = "NVIDIA's redist site, as a local mirror: manifests and tarballs";
      ram = 512;
    };
    forge = {
      role = "a git server: the lab's upstream, where the watcher's pins land";
      ram = 512;
      state = [ "/srv/git/lab.git:git" ]; # DIR:OWNER (git-daemon runs as git)
    };
    ci = {
      role = "watches redist, writes the pins, runs the gates, asks crl to promote";
      ram = 1024;
    };
    build1 = {
      role = "a builder";
      ram = 1536;
    };
    build2 = {
      role = "a second builder: the same derivation, the NAR hashes compared";
      ram = 1536;
    };
    cache = {
      role = "the signed binary cache (harmonia) and the channel";
      ram = 1024;
      state = [ "/var/www/channel" ];
    };
    client = {
      role = "a consumer: signed paths only; compiles a kernel with nvcc";
      ram = 1536;
    };
    monitor = {
      role = "Prometheus, Alertmanager and Grafana; the backups' mirror";
      ram = 1536;
      backup = "mirror";
    };
    backup = {
      role = "restic: the nightly backup of forge and the channel, its restore drill, the copy to monitor";
      ram = 768;
      backup = "primary";
    };
  };

  # the alerts' thresholds (nix/monitor.nix writes the rules from them;
  # docs/SLO.md explains them)
  slo = {
    # a backup older than this is stale (a nightly backup, and an hour's slack)
    backupMaxAgeHours = 25;
    # how long a probe may fail before its alert fires (short: the drill waits for it)
    probeFor = "30s";
  };
}

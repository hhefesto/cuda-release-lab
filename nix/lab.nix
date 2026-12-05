# The lab: infra/topology.nix's machines as NixOS VMs on one private network,
# and its drills as a NixOS test. `nix build .#checks.x86_64-linux.lab`
# runs it all and leaves every drill's real output in result/drills/;
# `nix run .#lab` starts the same VMs to work in by hand.
#
# What runs where:
#   redist   nginx: NVIDIA's manifests and tarballs, as NVIDIA lays them out;
#            `redist-publish` puts a release (or a tampered one) on it
#   forge    git daemon: the lab's upstream, where `crl cycle` pushes the pins
#   ci       `crl cycle`, `crl build`, `crl back` (spec/crl.bend)
#   build1/2 nix builds over ssh from ci; harmonia serves them, unsigned
#   cache    harmonia, signing with the lab's key; the channel, over nginx
#   client   `crl client`: the channel's toolkit, signed paths only
#
# The builds in build1/2 are real: the toolkit's derivation and its build
# tools are registered in each builder's store, its tarballs are not, so
# each builder fetches them from redist (the derivation's mirror is
# http://redist) and builds.
{
  pkgs,
  lib,
  topology,
  crl,
  tools,
  toolkitOf,
  sampleOf,
  nixpkgsSrc,
}:
let
  t = topology;
  releases = t.releases;

  # what the builders evaluate and build (nix/build.nix), with the sources
  # it reads; and the nixpkgs it imports
  labSrc = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../nix/build.nix
      ../nix/toolkit.nix
      ../nix/sample.nix
      ../sample/hello.cu
    ];
  };

  # an output's path, without making the host build it: the builders do
  outPath = d: builtins.unsafeDiscardStringContext "${d}";
  # a derivation whose output differs on every build: the reproducibility
  # drill (the builders evaluate the same expression)
  nondet = (import ../nix/build.nix { nixpkgs = nixpkgsSrc; }).nondet;

  # Every build tool the builders need, and nothing they build: the
  # toolkit's inputs with no tarballs (its pins emptied), fetchurl's inputs,
  # runCommand's. A builder evaluates nixpkgs itself, and since the paths
  # below are already in its store, it builds only the tarballs' fetches
  # (from redist), the toolkit and the sample.
  buildTools = [
    (pkgs.callPackage ../nix/toolkit.nix {
      pins = {
        release = "0";
        packages = { };
      };
    }).inputDerivation
    (lib.head (lib.attrValues (toolkitOf (lib.head releases) null).passthru.srcs)).inputDerivation
    (pkgs.runCommand "lab-tools" { } "").inputDerivation
  ];

  # lab-build REL ATTR: nix/build.nix's ATTR, with forge's pins for release
  # REL ("-": none), evaluated and built here; prints the output path
  labBuild = pkgs.writeShellApplication {
    name = "lab-build";
    runtimeInputs = [
      pkgs.git
      pkgs.nix
      pkgs.coreutils
    ];
    text = ''
      rel=$1; attr=$2; args=()
      if [ "$rel" != - ]; then
        rm -rf /var/lib/lab/forge
        git clone -q git://forge/lab.git /var/lib/lab/forge
        args=(--arg pins "/var/lib/lab/forge/pins/$rel.nix")
      fi
      drv=$(nix-instantiate ${labSrc}/nix/build.nix --arg nixpkgs ${nixpkgsSrc} "''${args[@]}" -A "$attr")
      echo "lab-build: $attr of $rel: $drv" >&2
      nix-store --realise "$drv"
    '';
  };

  # the lab's keys: no secret, the lab's own and only for it
  keys =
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
        ssh-keygen -q -t ed25519 -N "" -C lab-ci -f $out/ci
      '';

  # NVIDIA's layout: redistrib_X.Y.Z.json beside <pkg>/linux-x86_64/<tarball>
  mirror = pkgs.runCommand "lab-mirror" { } (
    lib.concatMapStringsSep "\n" (
      r:
      let
        # the tarballs as fetched from NVIDIA (the same paths: the hash fixes them)
        tk = toolkitOf r null;
      in
      ''
        mkdir -p $out/${r}
        cp ${../redist}/redistrib_${r}.json $out/${r}/
        ${lib.concatStringsSep "\n" (
          lib.mapAttrsToList (n: p: ''
            mkdir -p $out/${r}/$(dirname ${p.path})
            ln -s ${tk.passthru.srcs.${n}} $out/${r}/${p.path}
          '') tk.passthru.pins.packages
        )}
      ''
    ) releases
  );

  # redist-publish VERSION [PKG]: VERSION on the site; PKG's tarball, if
  # named, with a byte changed (the wrong-hash drill)
  publish = pkgs.writeShellApplication {
    name = "redist-publish";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.findutils
    ];
    text = ''
      v=$1; bad=''${2:-}
      cd ${mirror}/"$v"
      find . -type l -o -type f | while read -r f; do
        mkdir -p "/var/www/redist/$(dirname "$f")"
        rm -f "/var/www/redist/$f"
        case "$f" in
          ./"$bad"/*) { cat "$f"; printf x; } > "/var/www/redist/$f" ;;
          *) ln -s "${mirror}/$v/$f" "/var/www/redist/$f" ;;
        esac
      done
      grep -qx "$v" /var/www/redist/index.txt 2>/dev/null || echo "$v" >> /var/www/redist/index.txt
      echo "redist: $v published''${bad:+, $bad tampered}"
    '';
  };

  # lab-channel set V OUT NVCC FROM | back V: the cache's channel
  channel = pkgs.writeShellApplication {
    name = "lab-channel";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.nix
    ];
    text = ''
      d=/var/www/channel; mkdir -p $d; touch $d/history
      case $1 in
        set)
          nix --extra-experimental-features nix-command copy --no-check-sigs --from "$5" "$3"
          { echo "$2 $3 $4"; cat $d/history; } > $d/h.new && mv $d/h.new $d/history
          ;;
        back)
          tail -n +2 $d/history > $d/h.new && mv $d/h.new $d/history
          head -1 $d/history | grep -q "^$2 " || { echo "lab-channel: the history's head is not $2"; exit 1; }
          ;;
      esac
      head -1 $d/history > $d/current
      echo "channel: $(cat $d/current)"
    '';
  };

  common = {
    networking.firewall.enable = false;
    nix.settings = {
      substituters = lib.mkForce [ ];
      experimental-features = [ "nix-command" ];
    };
    documentation.enable = false;
  };

  builder =
    { ... }:
    {
      imports = [ common ];
      virtualisation = {
        memorySize = t.vms.build1.ram;
        cores = 2;
        diskSize = 6144;
        writableStoreUseTmpfs = false;
        # nixpkgs, the lab's expressions, and every build tool; not the
        # tarballs, not the toolkit
        additionalPaths = [
          nixpkgsSrc
          labSrc
        ]
        ++ buildTools;
      };
      environment.systemPackages = [
        labBuild
        pkgs.git
      ];
      services.openssh.enable = true;
      users.users.root.openssh.authorizedKeys.keyFiles = [ "${keys}/ci.pub" ];
      services.harmonia.cache.enable = true;
    };

  conf = name: text: pkgs.writeText name text;

  ciConf = conf "ci.conf" ''
    redist http://redist
    state /var/lib/lab
    cache cache
    builders build1 build2
    driver ${t.clientDriver}
    pkgs ${toString t.packages}
  '';

  clientConf = conf "client.conf" ''
    cache cache
    driver ${t.clientDriver}
    sample ${../sample/hello.cu}
    trusted lab-cache-1
  '';
in
{
  name = "cuda-release-lab";

  # under TCG (no /dev/kvm) everything is slow: generous timeouts
  globalTimeout = 4 * 3600;

  nodes = {
    redist =
      { ... }:
      {
        imports = [ common ];
        virtualisation.memorySize = t.vms.redist.ram;
        services.nginx = {
          enable = true;
          virtualHosts.redist = {
            default = true;
            root = "/var/www/redist";
          };
        };
        systemd.tmpfiles.rules = [ "d /var/www/redist 0755 root root -" ];
        environment.systemPackages = [ publish ];
      };

    forge =
      { pkgs, ... }:
      {
        imports = [ common ];
        virtualisation.memorySize = t.vms.forge.ram;
        environment.systemPackages = [ pkgs.git ];
        services.gitDaemon = {
          enable = true;
          basePath = "/srv/git";
          exportAll = true;
          options = "--enable=receive-pack";
        };
        systemd.services.lab-repo = {
          wantedBy = [ "multi-user.target" ];
          before = [ "git-daemon.service" ];
          serviceConfig.Type = "oneshot";
          path = [ pkgs.git ];
          script = ''
            mkdir -p /srv/git
            [ -d /srv/git/lab.git ] || git init -q --bare -b master /srv/git/lab.git
            chown -R git /srv/git
          '';
        };
      };

    ci =
      { pkgs, ... }:
      {
        imports = [ common ];
        virtualisation.memorySize = t.vms.ci.ram;
        virtualisation.diskSize = 2048;
        environment.systemPackages = [
          crl
          tools
          pkgs.curl
          pkgs.git
          pkgs.openssh
        ];
        environment.etc."lab/ci.conf".source = ciConf;
        programs.ssh.extraConfig = ''
          StrictHostKeyChecking no
          UserKnownHostsFile /dev/null
          LogLevel ERROR
        '';
        system.activationScripts.lab-ci-key = ''
          mkdir -p /root/.ssh /var/lib/lab
          install -m 600 ${keys}/ci /root/.ssh/id_ed25519
        '';
      };

    build1 = builder;
    build2 = builder;

    cache =
      { ... }:
      {
        imports = [ common ];
        virtualisation = {
          memorySize = t.vms.cache.ram;
          diskSize = 4096;
          writableStoreUseTmpfs = false;
        };
        services.openssh.enable = true;
        users.users.root.openssh.authorizedKeys.keyFiles = [ "${keys}/ci.pub" ];
        services.harmonia.cache = {
          enable = true;
          signKeyPaths = [ "${keys}/cache.secret" ];
        };
        services.nginx = {
          enable = true;
          virtualHosts.cache = {
            default = true;
            root = "/var/www";
          };
        };
        systemd.tmpfiles.rules = [ "d /var/www/channel 0755 root root -" ];
        environment.systemPackages = [ channel ];
      };

    client =
      { pkgs, ... }:
      {
        imports = [ common ];
        virtualisation = {
          memorySize = t.vms.client.ram;
          cores = 2;
          diskSize = 4096;
          writableStoreUseTmpfs = false;
        };
        nix.settings = {
          trusted-public-keys = lib.mkForce [ (lib.fileContents "${keys}/cache.public") ];
          require-sigs = true;
        };
        environment.systemPackages = [
          crl
          pkgs.curl
        ];
        environment.etc."lab/client.conf".source = clientConf;
      };
  };

  testScript = ''
    import os, time

    out = os.environ.get("out", "/tmp/cuda-release-lab")
    os.makedirs(out + "/drills", exist_ok=True)
    lab_log: list[str] = []

    def record(name, machine, cmd, want_ok):
        t0 = time.time()
        status, text = machine.execute(cmd + " 2>&1")
        secs = time.time() - t0
        body = f"$ {cmd}    # on {machine.name}\n{text}\n[exit {status}, {secs:.0f} s]\n"
        with open(f"{out}/drills/{name}.txt", "w") as f:
            f.write(body)
        lab_log.append(f"{name}: exit {status}, {secs:.0f} s")
        print(body)
        assert (status == 0) == want_ok, f"{name}: exit {status}, expected {'0' if want_ok else 'non-zero'}"
        return text

    def channel():
        return client.succeed("curl -sf http://cache/channel/current").split()[0]

    t_boot = time.time()
    start_all()
    for m in [redist, forge, ci, build1, build2, cache, client]:
        m.wait_for_unit("multi-user.target")
    cache.wait_for_unit("harmonia.socket")
    build1.wait_for_unit("harmonia.socket")
    build2.wait_for_unit("harmonia.socket")
    redist.wait_for_unit("nginx.service")
    cache.wait_for_unit("nginx.service")
    forge.wait_for_unit("git-daemon.service")
    lab_log.append(f"boot: 7 VMs in {time.time() - t_boot:.0f} s")
    ci.succeed("git clone -q git://forge/lab.git /var/lib/lab/forge 2>&1")
    ci.succeed("git -C /var/lib/lab/forge config user.name lab-ci && git -C /var/lib/lab/forge config user.email ci@lab && mkdir -p /var/lib/lab/forge/pins")

    # 1. the first release: NVIDIA publishes 13.4.3, it goes through every gate
    redist.succeed("redist-publish ${lib.head releases}")
    record("01-release-${lib.head releases}", ci, "crl cycle /etc/lab/ci.conf", True)
    record("02-client-${lib.head releases}", client, "crl client /etc/lab/client.conf", True)
    assert channel() == "${lib.head releases}"

    # drill: a wrong hash. 13.5.0 arrives with cuda_crt's tarball changed
    redist.succeed("redist-publish ${lib.last releases} cuda_crt")
    text = record("d1-wrong-hash", ci, "crl cycle /etc/lab/ci.conf", False)
    assert "sha256 cuda_crt: the manifest says" in text
    assert channel() == "${lib.head releases}", "the channel moved on a wrong hash"

    # NVIDIA's real files: 13.5.0 goes through
    redist.succeed("redist-publish ${lib.last releases}")
    record("03-release-${lib.last releases}", ci, "crl cycle /etc/lab/ci.conf", True)
    assert channel() == "${lib.last releases}"
    record("04-client-${lib.last releases}", client, "crl client /etc/lab/client.conf", True)
    record("05-nothing-new", ci, "crl cycle /etc/lab/ci.conf", True)

    # drill: a client whose driver is too old for CUDA 13 (R575)
    text = record("d3-old-driver", client, "crl client /etc/lab/client.conf 575.57.08", False)
    assert "REFUSED" in text

    # drill: a derivation whose output differs between the builders
    text = record("d4-not-reproducible", ci, "crl build /etc/lab/ci.conf lab-nondet - nondet", False)
    assert "reproducible lab-nondet: build1 gave" in text

    # drill: an unsigned path (build2's harmonia signs nothing)
    text = record("d5-unsigned", client, "nix copy --from http://build2:5000 ${outPath nondet}", False)
    assert "signature" in text

    # drill: 13.5.0 turns out bad after release; the channel goes back
    record("d6-rollback", ci, "crl back /etc/lab/ci.conf", True)
    assert channel() == "${lib.head releases}"
    record("06-client-after-rollback", client, "crl client /etc/lab/client.conf", True)
    record("07-forge-log", forge, "git -c safe.directory='*' -C /srv/git/lab.git log --format='%h %ad %s' --date=short master", True)

    with open(f"{out}/summary.txt", "w") as f:
        f.write("\n".join(lab_log) + "\n")
    print("\n".join(lab_log))
  '';
}

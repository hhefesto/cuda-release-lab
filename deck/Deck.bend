import Base
import ./bend-deck/Doc.bend as D
import ./bend-deck/Nav.bend as N
import ./LawCode.bend as LC
import ./Drills.bend as Dr

# The deck: a CUDA release lab, for NVIDIA's Kitmaker team (JR2029346,
# "Senior Software Engineer, Nix Packaging and Release Automation"). Every
# claim says what kind it is (done, proved, tested, measured, claimed, open,
# lead, decided) and where it comes from; what has not run says so.

def repo(+s: String) -> String:
  "cuda-release-lab (github.com/hhefesto/cuda-release-lab), " ++ s

def run(+s: String) -> String:
  "the lab's run on olimpo (nix build .#checks.x86_64-linux.lab; result/drills/), " ++ s

def gpu.src(+s: String) -> String:
  repo("gpu/runs/2026-12-05 (" ++ s ++ "); spec/Gpu.bend, gpu/box.sh, gpu/rent.sh")

def job() -> String:
  "NVIDIA, JR2029346 (nvidia.wd5.myworkdayjobs.com; discourse.nixos.org/t/81349)"

def s.title() -> D.Slide:
  D.Slide{"cuda-release-lab · 2026-12-05", "CUDA releases, from NVIDIA's manifest to a signed Nix cache, decided in Bend", [
    D.P{"A release pipeline for CUDA in Nix, the job's subject, built small and run whole: NVIDIA's own redist manifests (CUDA 13.4.3 and 13.5.0) go through a watcher, pins, two builders, a signed binary cache and a client that compiles a kernel with nvcc. Nine NixOS VMs on one workstation, on a network with no route out: no remote server, and nothing rented but two GPU boxes for under three minutes, where the driver rules were seen on hardware (slide 15). Two of them run the lab the way directo's production is run: Prometheus, Alertmanager and Grafana watch every VM and probe what clients see, and restic backs up the forge and the channel nightly, restores the snapshot and compares it file by file, and copies it to a mirror. Every decision the pipeline makes (is this release newer, does the tarball match its manifest, did both builders agree, does this toolkit run on that driver, may the channel move) is a function in Bend with laws, proven and rechecked by a Lean-verified kernel; Nix and shell only fetch, build, copy and serve."},
    D.Cards{[
      D.Card{"9 VMs", "redist, forge, ci, build1, build2, cache, client, monitor, backup: one NixOS test, on olimpo (no /dev/kvm: QEMU emulates)", D.KDone{}, repo("nix/lab.nix, nix/ops.nix, infra/topology.nix")},
      D.Card{Dr.cards.drills(), "drills run in the VMs, each a must-fail with its real output (slides 9-13)", D.KMeasured{}, run(Dr.when())},
      D.Card{"73", "laws: 47 of the release logic, 26 of running the lab (its rules, backups, restore drill), proven in Bend and rechecked by BendTT's kernel (--verdict)", D.KProved{}, repo("LAWS.bend, OPS_LAWS.bend, PROOF.bend, OPS_PROOF.bend")},
      D.Card{"3 × same NAR", "each toolkit (13.4.3, 13.5.0) built on olimpo, build1 and build2: one NAR hash per release, three builds each", D.KMeasured{}, run(Dr.when() ++ "; nix path-info on olimpo")},
      D.Card{"14 of 16", "on two rented GPUs, what each toolkit's programs did against what the driver rules say; the 2 that fail are one test of ana's, wrong on the GPU (slide 15)", D.KMeasured{}, gpu.src("A.verdict, B.verdict")}]},
    D.Claim{D.KDecided{}, "\"no rented or remote server (all in a net of local VMs)\"; and, olimpo's BIOS having virtualization off: \"work with what you currently have\". Later that day, for the GPU stage alone (slide 15): \"Do rent for two hours max on the smallest and cheapest gpu rented box\".", "the owner, 2026-12-05"},
    D.Note{"Each claim is marked: done (built and committed), proved (Bend's checker and the BendTT kernel accept it), tested (a check that runs), measured (a run's output, quoted), claimed (a document says so), open, lead (proposed), decided. Keys: → or space for next, ← back, a for all slides."}]}

def s.job() -> D.Slide:
  D.Slide{"The job", "What the posting asks, and the part of the lab that shows it", [
    D.Tbl{["the posting asks for", "the lab"], [
      ["Nix packages for the CUDA Toolkit, cuDNN and TensorRT: dependencies, compatibility, reproducibility", "`nix/toolkit.nix`: a toolkit (nvcc, cudart, crt, nvvm, cccl, cuobjdump) built from NVIDIA's linux-x86_64 tarballs, each fixed by its manifest's sha256; ELF files patched to the store (libcuda.so.1, the driver's, the one library allowed missing); two builds compared byte for byte."],
      ["Automation from a new release to a generated, tested and delivered package", "`crl cycle` on `ci`: sees a new release on `redist`, diffs its manifest, checks every tarball, writes the pins (`pins/X.Y.Z.nix`) and pushes them to `forge`, builds on both builders, compiles the sample, checks the driver, and only then moves the channel on `cache`."],
      ["Clear diagnostics, recovery from failures", "Five drills (slides 9-10): a wrong hash, a toolkit too new for a driver, two builders that disagree, an unsigned path, a rollback, each with the message it prints, word for word. Every gate names what failed and why."],
      ["Running it: diagnostics and recovery once it is live", "`monitor`: Prometheus scrapes every VM and probes the cache, the channel, redist and forge; 12 alerts, each with its runbook section (a Bend rule checks it), Alertmanager, a provisioned Grafana dashboard. `backup`: restic, a restore drill that compares every file with live, a mirror, and a restore that brought the forge back (slides 12-13)."],
      ["Binary caches and artifact repositories", "`cache`: one address, any backend: S3 (Garage) by default, a static file cache, or harmonia, picked by one line of `infra/topology.nix`, each with its own test; every path signed with the lab's key, and the client takes nothing else. Outside the lab, what is free goes to cache.hhefesto.dev under its own key; a law keeps NVIDIA's toolkits out of it (slide 11). The channel (current, history) is a file the cache serves, moved only by `crl`."],
      ["CUDA driver and runtime compatibility", "`compat` in `spec/Release.bend`: NVIDIA's minor version compatibility (13.x on R580 and newer) and each release's own driver branch, from NVIDIA's manifests, with laws. Seen on hardware once (slide 15): a driver that runs 13.4 in full and 13.5 only as minor, and a driver that refuses both."],
      ["Contributing upstream to nixpkgs", "The pins are NVIDIA's manifests in nixpkgs' own vocabulary (`redistrib_X.Y.Z.json`, the same files nixpkgs keeps); the lab's base is the nixpkgs olimpo runs, whose `cudaPackages` already has 13.5. No PR is opened without the owner's OK."]],
      job()},
    D.Claim{D.KClaimed{}, "The posting: remote US, 12+ years, strong nixpkgs experience; binary caches and CUDA driver/runtime compatibility named as pluses. One listing gave Nov 23, 2026 as the date applications were accepted until; on 2026-12-05 NVIDIA's careers site still listed it, open to apply.", job()}]}

def s.flow() -> D.Slide:
  D.Slide{"The flow", "A release, from NVIDIA's site to a client's nvcc", [
    D.Anim{"flow", 4n, 2n,
      [D.Band{0n, 1n, "NVIDIA", D.ZWorld{}}, D.Band{1n, 2n, "the lab's pipeline", D.ZGate{}}, D.Band{3n, 1n, "delivery", D.ZProd{}}], [
      D.Stop{0n, 0n, "redist", "manifests, tarballs", D.ZWorld{}},
      D.Stop{1n, 0n, "ci", "crl cycle (Bend)", D.ZGate{}},
      D.Stop{2n, 0n, "forge", "git: the pins", D.ZDev{}},
      D.Stop{1n, 1n, "build1", "nix-store --realise", D.ZStage{}},
      D.Stop{2n, 1n, "build2", "the same derivation", D.ZStage{}},
      D.Stop{3n, 0n, "cache", "S3 (Garage), signed", D.ZData{}},
      D.Stop{3n, 1n, "client", "driver R580; nvcc", D.ZProd{}}], [
      D.Hop{0n, 1n, "manifest", "NVIDIA publishes CUDA 13.5.0: `redistrib_13.5.0.json` and its tarballs appear on redist. `crl cycle` sees a release newer than the channel's, reads the manifest (six packages), says what changed, fetches every tarball and checks each against its manifest's sha256. A wrong one stops the release here (drill 1).", D.Lands{}},
      D.Hop{1n, 2n, "pins", "`crl pins` writes `pins/13.5.0.nix` from the manifest; ci commits it and pushes it to forge: the builders build from it.", D.Lands{}},
      D.Hop{1n, 3n, "build", "Over ssh, build1 realises the toolkit's derivation: its fixed-output fetches go to redist (the tarballs are not in its store), then the tree is unpacked and patched.", D.Lands{}},
      D.Hop{1n, 4n, "build", "build2 does the same at the same time. ci compares the two outputs' NAR hashes: different bytes stop the release (drill 3). build1 also compiles the sample with the new nvcc.", D.Lands{}},
      D.Hop{3n, 5n, "promote", "Every gate passed and the release is newer: `crl` moves the channel. The cache copies the toolkit from build1, signs it with the lab's key and uploads it to its S3 bucket.", D.Lands{}},
      D.Hop{5n, 6n, "signed", "The client reads the channel, checks the toolkit against its driver (13.5 on R580: minor version compatibility), fetches it with signatures required, and compiles a kernel to sm_90 SASS.", D.Lands{}},
      D.Hop{4n, 6n, "unsigned", "build2's harmonia signs nothing: the client refuses its paths (drill 4).", D.Refused{}}],
      repo("nix/lab.nix, spec/crl.bend")},
    D.Claim{D.KMeasured{}, "This flow ran: CUDA 13.4.3, then 13.5.0, went through it in the VMs (slide 8).", run(Dr.when())}]}

def s.topology() -> D.Slide:
  D.Slide{"The machines", "One source of truth: `infra/topology.nix`", [
    D.P{"The releases the lab carries, the packages it builds, the clients' driver, the nine machines (with what each keeps that must be backed up, and which holds a backup copy) and the alerts' thresholds are written once. `flake.nix` builds the toolkits and checks the pins from it; `nix/lab.nix` and `nix/ops.nix` make the VMs and the configs `crl` reads from it; `nix/facts.nix` reads the VMs back, as built, for the rules of slide 14."},
    D.Pre{"{ releases = [ \"13.4.3\" \"13.5.0\" ];             # NVIDIA's manifests, redist/redistrib_X.Y.Z.json\n  packages = [ \"cccl\" \"cuda_crt\" \"cuda_cudart\" \"cuda_cuobjdump\" \"cuda_nvcc\" \"libnvvm\" ];\n  clientDriver = \"580.95.05\";                     # checked by compat (spec/Release.bend)\n  cache = { backend = \"s3\"; backends = [ \"s3\" \"files\" \"harmonia\" ]; public = ...; };\n  vms = { redist = ...; forge = ...; ci = ...; build1 = ...; build2 = ...; cache = ...; client = ...; monitor = ...; backup = ...; };\n  # forge:   state = [ \"/srv/git/lab.git:git\" ];   cache: state = [ \"/var/www/channel\" ];\n  # backup:  backup = \"primary\";                  monitor: backup = \"mirror\";\n  slo = { backupMaxAgeHours = 25; probeFor = \"30s\"; };\n}"},
    D.Tbl{["VM", "RAM", "what it runs"], [
      ["redist", "512 MiB", "nginx: NVIDIA's layout, `redistrib_X.Y.Z.json` beside `<pkg>/linux-x86_64/<tarball>`; `redist-publish` puts a release on it (or a tampered one)."],
      ["forge", "512 MiB", "git daemon: the lab's upstream; ci pushes each release's pins."],
      ["ci", "1 GiB", "`crl cycle`, `crl build`, `crl back`: the pipeline, in Bend (`spec/crl.bend`)."],
      ["build1, build2", "1.5 GiB each", "Nix builders over ssh: `lab-build` clones forge, evaluates `nix/build.nix` with the release's pins (nixpkgs and the build tools are in their stores; the tarballs and the toolkit are not), and builds; harmonia, unsigned."],
      ["cache", "1.5 GiB", "the binary cache at `cache:5000`, signed with `lab-cache-1`: Garage (S3) behind nginx by default, or files, or harmonia (`nix/cache.nix`); nginx serves the channel (`current`, `history`)."],
      ["client", "1.5 GiB", "`crl client`: takes only paths signed by `lab-cache-1` (`require-sigs`), checks its driver, compiles with nvcc."],
      ["monitor", "1.5 GiB", "Prometheus (every VM's node_exporter; blackbox probes), Alertmanager, Grafana; the backups' mirror (restic over sftp)."],
      ["backup", "768 MiB", "restic: `crl backup` nightly (pull, snapshot, restore drill, mirror, metrics), `crl restore`."],
      ["every VM", "", "node_exporter, with a textfile directory: the channel (cache) and the backups (backup) report through it."]],
      repo("infra/topology.nix, nix/lab.nix")},
    D.Claim{D.KDecided{}, "No KVM: olimpo's BIOS has SVM off (\"SVM disabled (by BIOS)\" in its kernel log), so QEMU emulates every instruction (TCG). The lab runs anyway, slowly; turning SVM on in the BIOS speeds it up with no change to the lab.", "olimpo's journalctl -k, 2026-12-05; the owner: \"work with what you currently have\""}]}

def s.package() -> D.Slide:
  D.Slide{"The package", "A toolkit from NVIDIA's tarballs: `nix/toolkit.nix`", [
    D.P{"The pins (`pins/13.5.0.nix`) are what `crl pins` writes from NVIDIA's manifest: for each package its version, its path under NVIDIA's redist, its sha256 and size. The toolkit fetches each tarball by that hash (from NVIDIA's site, or from the lab's redist: the hash fixes the bytes either way), unpacks all six into one tree, the layout `nvcc.profile` expects, patches every ELF file to the Nix store, and wraps nvcc with its host compiler."},
    D.Pre{Dr.pins()},
    D.Tbl{["step", "what went wrong first, and the fix"], [
      ["link", "`ld: cannot find -lcudadevrt`, `-lcudart_static`: `nvcc.profile` links from `lib64`, the tarballs ship `lib`. The fix: `ln -s lib $out/lib64`."],
      ["patch", "`autoPatchelfHook` finds every library in the store but one: `libcuda.so.1`, the driver's, which comes from the machine at run time; the only `autoPatchelfIgnoreMissingDeps`."],
      ["licence", "CUDA is unfree: allowed for the lab's toolkit by name (`allowUnfreePredicate`), nothing else."]],
      repo("nix/toolkit.nix; the first build's log, olimpo 2026-12-05")},
    D.Pre{Dr.sample()},
    D.Claim{D.KMeasured{}, "Built on olimpo for 13.4.3 and 13.5.0: nvcc reports release 13.4, V13.4.92 and release 13.5, V13.5.37, compiles the sample to sm_90 SASS (cuobjdump lists two sm_90 cubins), and the binary starts: with no GPU and no driver it reports cudart 13050, driver 0. A rebuild of the 13.5.0 toolkit gave the same NAR hash.", repo("nix/sample.nix; .#sample-13_5_0, .#sample-13_4_3, nix build --rebuild .#toolkit-13_5_0")},
    D.Tbl{["toolkit", "olimpo (the host)", "build1 (a VM)", "build2 (a VM)"], [
      ["13.4.3", "sha256:11psb4zh…xald6ab", "sha256:11psb4zh…xald6ab", "sha256:11psb4zh…xald6ab"],
      ["13.5.0", "sha256:1pgy9b93…hxb48xm6", "sha256:1pgy9b93…hxb48xm6", "sha256:1pgy9b93…hxb48xm6"]],
      run(Dr.when() ++ "; olimpo's nix path-info, converted to nix32")}]}

def s.compat() -> D.Slide:
  D.Slide{"Compatibility", "Does this toolkit run on that driver? NVIDIA's rules, as a function", [
    D.P{"Minor version compatibility: an application built with any CUDA 13.x runs on a driver of branch 580 or newer, with a limited feature set (PTX newer than the driver can't be JIT-compiled, so it must carry SASS for its GPU). A toolkit's own features need its own branch. `compat` answers full, minor, or refused, with the reason, and the client checks it before it fetches anything."},
    D.Tbl{["CUDA", "its own driver", "the oldest it runs on", "where from"], [
      ["13.5", "620.70.06 (R620)", "580.65.06", "nixpkgs' copy of NVIDIA's driver manifest redistrib_620.70.06.json (cuda_compat, cuda_variant 13.5)"],
      ["13.4", "615.71.10 (R615)", "580.65.06", "redistrib_615.71.10.json (cuda_compat, cuda_variant 13.4)"],
      ["13.3", "610.43.02", "580.65.06", "redistrib_13.3.1.json, nvidia_driver"],
      ["13.2", "595.71.05", "580.65.06", "redistrib_13.2.2.json, nvidia_driver"],
      ["13.1", "590.48.01", "580.65.06", "redistrib_13.1.2.json, nvidia_driver"],
      ["13.0", "580.65.06", "580.65.06", "CUDA 13.0 release notes (13.0 GA)"],
      ["12.x", "", "525.60.13", "CUDA compatibility guide (minor version compatibility)"]],
      "NVIDIA's manifests as nixpkgs keeps them (pkgs/development/cuda-modules/_cuda/manifests, nixpkgs c555305); docs.nvidia.com/deploy/cuda-compatibility"},
    D.Pre{"$ crl compat 13.5.37 620.70.06\nCUDA 13.5.37 on driver 620.70.06: full: every feature of the toolkit\n$ crl compat 13.5.37 580.95.05\nCUDA 13.5.37 on driver 580.95.05: minor version compatibility only: driver 580.95.05 is older than 620.70.06, CUDA 13.5's own; ship SASS for the GPU (newer PTX can't be JIT-compiled)\n$ crl compat 13.5.37 575.57.08                      # exit 1\nCUDA 13.5.37 on driver 575.57.08: REFUSED: driver 575.57.08 is older than 580.65.06, the oldest that runs CUDA 13.x"},
    D.Claim{D.KProved{}, "Seven laws pin the rules down on NVIDIA's own versions: 13.5 on R620 full, 13.4 on R620 full, 13.5 on R580 minor, 13.5 on R575 refused, 12.9 on R575 minor, an unknown major refused, a driver that isn't a version refused (slide 7).", repo("LAWS.bend")},
    D.Claim{D.KMeasured{}, "The three lines above: crl, compiled from spec/crl.bend, on olimpo.", repo("spec/crl.bend; olimpo, 2026-12-05")}]}

def laws.head() -> List<&2, String>:
  ["law", "it says", "what it keeps from happening"]

def s.laws() -> D.Slide:
  D.Slide{"The laws", "Every decision, as a law: click one for its code", [
    D.P{"`LAWS.bend` states them, `PROOF.bend` proves them, and `bend PROOF.bend --verdict` checks the proofs twice, the second time with BendTT's kernel, which has a proof in Lean. Most are facts about NVIDIA's real versions, checked by computing both sides; two hold for every input (the first two below)."},
    D.Laws{laws.head(), [
      D.Law{"failed_gate_holds", "For every gate, reason, other gates and versions: a release whose first gate failed is held.", "A failure can't be outvoted: no number of passing gates promotes a release with a failed one.", LC.failed_gate_holds()},
      D.Law{"unsigned_refused", "For every list of trusted keys: an unsigned path is refused.", "Trusting more keys never lets an unsigned path in.", LC.unsigned_refused()},
      D.Law{"every_failure_named", "A held release lists every failed gate, in order, with its reason.", "The diagnostic is the whole story: no failure is hidden behind the first.", LC.every_failure_named()},
      D.Law{"same_release_holds", "The channel doesn't move to the release it already has.", "Running the pipeline twice changes nothing.", LC.same_release_holds()},
      D.Law{"older_release_holds", "The channel doesn't move to an older release.", "A stale or replayed manifest can't take the channel back; only `crl back` can.", LC.older_release_holds()},
      D.Law{"all_pass_newer_promotes", "Every gate passed and the release is newer: promote.", "A good release isn't held for nothing.", LC.all_pass_newer_promotes()},
      D.Law{"rollback_to_previous", "A rollback goes to the release before the current one.", "Recovery is one step, to a release that was good.", LC.rollback_to_previous()},
      D.Law{"no_rollback_from_first", "With one release, there is nothing to roll back to: hold.", "A rollback can't empty the channel.", LC.no_rollback_from_first()},
      D.Law{"wrong_hash_fails", "A tarball whose sha256 differs from its manifest's fails, with both hashes.", "A changed file on the mirror is caught before anything is built from it.", LC.wrong_hash_fails()},
      D.Law{"missing_file_fails", "A package with no file on the mirror fails.", "A half-published release can't pass.", LC.missing_file_fails()},
      D.Law{"different_nar_not", "Two builds with different NAR hashes fail, naming both.", "Nothing reaches the cache that only one machine can make.", LC.different_nar_not()},
      D.Law{"changes_13_4_to_13_5", "A new manifest's changes: bumped, kept, added and dropped, package by package.", "The release note is computed, not written.", LC.changes_13_4_to_13_5()},
      D.Law{"back_is_seen", "A manifest that takes a package back to an older version is seen.", "A downgrade inside a release can't slip through as a bump.", LC.back_is_seen()},
      D.Law{"ten_after_nine", "13.10 comes after 13.9: versions order as numbers, not as text.", "The watcher won't think 13.10 is older than 13.9.", LC.ten_after_nine()},
      D.Law{"r575_refuses_13", "CUDA 13.5 on driver 575.57.08 (a 12.x branch): refused.", "No client is handed a toolkit its driver can't run.", LC.r575_refuses_13()},
      D.Law{"r580_runs_13_5_minor", "CUDA 13.5 on driver 580.95.05: minor version compatibility only.", "The limit (SASS needed, no newer PTX) is said, not hidden.", LC.r580_runs_13_5_minor()},
      D.Law{"own_driver_full", "CUDA 13.5 on its own driver, 620.70.06: full.", "The table matches NVIDIA's manifests.", LC.own_driver_full()},
      D.Law{"signer_of_path_info", "The signer is read from `nix path-info --sigs`'s line.", "The client's check reads the real signature, not a guess.", LC.signer_of_path_info()},
      D.Law{"copy_catches_up", "For every bound, sources and snapshot lists: after a copy, a fresh primary means a fresh mirror.", "A mirror that missed copies (asleep, unreachable) is caught up by the next good run.", LC.copy_catches_up()},
      D.Law{"prune_fresh", "For every n: pruning to the newest n and every still-good snapshot never changes freshness.", "Retention can't forget the last good backup.", LC.prune_fresh()},
      D.Law{"drill_empty_live_fails", "A restore compared with an empty live fails.", "A backup of nothing can't pass its drill by matching nothing.", LC.drill_empty_live_fails()},
      D.Law{"copies_named", "Both copies on forge, and no mirror: four failures, each named.", "A backup kept on the machine it protects is caught before the lab runs.", LC.copies_named()},
      D.Law{"check_both", "For every two checks and facts: their failures are the first's, then the second's.", "Adding a rule never hides another's failures.", LC.check_both()}],
      repo("LAWS.bend, PROOF.bend, spec/Release.bend, OPS_LAWS.bend, OPS_PROOF.bend, spec/Ops.bend")},
    D.Claim{D.KProved{}, "All 70 laws: `bend PROOF.bend --verdict` (44, the release) and `bend OPS_PROOF.bend --verdict` (26, running the lab) print ALL PROOFS CHECK. A false law (13.5 on R575 as minor; a restore that lost a file as good as live) makes Bend print SOME PROOFS FAIL, naming it: two flake checks keep it so (slide 14).", repo("checks.proofs, checks.ops-proofs, checks.release-must-fail, checks.spec-must-fail")}]}

def s.run() -> D.Slide:
  D.Slide{"The run", "Two releases through the nine VMs", [
    D.P{"The NixOS test boots the nine VMs, publishes CUDA 13.4.3 on redist, runs `crl cycle` on ci and then the client; then the same for 13.5.0, after drill 1 (slide 9). Below: 13.5.0 going through, and the client taking it. The output is the run's own, cut only where it says so."},
    D.Pre{Dr.release()},
    D.Pre{Dr.client()},
    D.Tbl{["step", "time"], Dr.times(), run(Dr.when())},
    D.Claim{D.KMeasured{}, "Times are under QEMU's emulation (no KVM), the slowest way this lab can run.", run(Dr.when())}]}

def s.drills() -> D.Slide:
  D.Slide{"Drills", "Must-fail: each failure, and what the pipeline says", [
    D.P{"Each drill makes one thing go wrong on purpose. The test asserts it fails, and how; the output is the VMs' own."},
    D.Pre{Dr.d1()},
    D.Pre{Dr.d3()},
    D.Claim{D.KMeasured{}, "Drill 1: CUDA 13.5.0 published with one byte added to cuda_crt's tarball: held before anything was built; the channel stayed on 13.4.3. Drill 2: the client with an R575 driver refuses 13.5 before fetching it.", run(Dr.when())}]}

def s.drills2() -> D.Slide:
  D.Slide{"Drills", "Builders that disagree, an unsigned path, a rollback", [
    D.Pre{Dr.d4()},
    D.Pre{Dr.d5()},
    D.Pre{Dr.d6()},
    D.Claim{D.KMeasured{}, "Drill 3: a derivation that writes the time into its output, built on both builders: the NAR hashes differ and the gate names both. Drill 4: build2's unsigned harmonia: Nix refuses the path. Drill 5: `crl back` takes the channel from 13.5.0 to 13.4.3, and the client follows.", run(Dr.when())},
    D.Claim{D.KOpen{}, "Not yet a drill: a library missing from a closure (a broken RPATH caught by a check, not at run time on a GPU machine).", repo("PLAN.md")}]}

def alerts.head() -> List<&2, String>:
  ["alert", "fires when", "severity"]

def cache.head() -> List<&2, String>:
  ["backend", "what holds the NARs", "who holds the key", "its test"]

def s.cache() -> D.Slide:
  D.Slide{"The cache", "One address, any backend; nothing unfree goes public", [
    D.P{"Every backend answers at `cache:5000` and signs with `lab-cache-1`, so the builders, the client, the monitor's probe and the drills don't change when it does: `infra/topology.nix` says `cache.backend = \"s3\"`, and one word swaps it. `lab-cache-put OUT FROM` is the whole interface (`nix/cache.nix`)."},
    D.Tbl{cache.head(), [
      ["s3 (the default)", "Garage, an S3 store; nginx serves the bucket", "no server: each path is signed once, at upload", "checks.cache-s3"],
      ["files", "a directory of signed files; a static server", "no server", "checks.cache-files"],
      ["harmonia", "the cache VM's own Nix store", "the cache VM: it signs as it serves", "checks.cache-harmonia"]],
      repo("nix/cache.nix, nix/cache-test.nix, infra/topology.nix")},
    D.P{"S3 is the default because it is the shape of cache.nixos.org (objects in S3, a CDN in front): the server holds no key and can be any number of machines. The same three-VM test runs against each: the cache takes a closure from a builder that signs nothing; a client that trusts another key refuses it; the client that trusts `lab-cache-1` takes it, signed; the backend stops and `:5000` stops answering; it starts and answers again."},
    D.Claim{D.KTested{}, "All three passed on olimpo (2026-12-05, under QEMU: s3 253 s, files 281 s, harmonia 247 s). Each refused the path for the client trusting another key (`lacks a signature by a trusted key`), and each served it with the very same signature, `lab-cache-1:YAHLsiD4o746...`: Ed25519 is deterministic, so the backend is invisible to the client.", repo("checks.cache-s3, checks.cache-files, checks.cache-harmonia")},
    D.P{"Outside the lab, the public plug: `nix run .#cache-publish` signs what the lab makes that is free (crl, its tools, this deck) on olimpo with `cuda-release-lab-1`, a key that never leaves it, and uploads only what cache.nixos.org lacks to cache.hhefesto.dev/cuda-release-lab, the same way directo's cache is fed. First the gate, in Bend: a closure with any toolkit or NVIDIA tarball in it is refused, so the sample (which links CUDA's runtime) stays in the lab."},
    D.Pre{"$ nix run .#cache-publish -- --dry-run\n...-crl                      pass  public: nothing unfree in the closure\n...-crl-tools                pass  public: nothing unfree in the closure\n...-cuda-release-lab-deck-www pass  public: nothing unfree in the closure\n...-cuda-lab-sample-13.5.0   FAIL  public: unfree, stays in the lab: /nix/store/qhzh...-cuda-lab-toolkit-13.5.0\nclosure 17 paths; on cache.nixos.org 14; to sign and upload 3"},
    D.Laws{laws.head(), [
      D.Law{"unfree_closure_stays", "A closure with an unfree path is refused, naming it.", "NVIDIA's licence is a gate, not a habit: the toolkit can't leak into a public cache.", LC.unfree_closure_stays()},
      D.Law{"free_closure_public", "A closure with nothing unfree may go.", "The gate doesn't block what is ours to share.", LC.free_closure_public()},
      D.Law{"empty_closure_public", "For every list of unfree paths: an empty closure may go.", "The gate refuses for a reason, never by default.", LC.empty_closure_public()}],
      repo("LAWS.bend, spec/Release.bend (publish), flake.nix (cache-publish)")}]}

def s.ops() -> D.Slide:
  D.Slide{"Watching it", "Prometheus, Alertmanager and Grafana, in the `monitor` VM", [
    D.P{"What directo's production box taught (enc's `xty-observability.nix`), on the lab's VMs: Prometheus scrapes every VM's node_exporter every 5 s and probes what the clients see; the lab's own tools report through node_exporter's textfile directory (the channel's release on cache, each backup's time and drill verdict on backup). The rules come from `infra/topology.nix`'s `slo`; every alert names its section of `docs/RUNBOOK.md`, and a Bend rule fails the build if one has none."},
    D.Tbl{alerts.head(), [
      ["LabChannelFastBurn", "the channel's probe failing 14.4x faster than its 99.5% budget allows, over 5 min and over 1 h", "critical"],
      ["LabCacheDown, LabChannelDown", "`cache:5000/nix-cache-info`, `cache/channel/current` failing for 30 s", "critical"],
      ["LabRedistDown, LabForgeDown", "redist (HTTP), forge (git, TCP 9418) failing for 30 s", "critical"],
      ["LabVmDown, LabDiskFull", "a VM's exporter silent for 1 min; a disk over 90% for 5 min", "critical, warning"],
      ["LabBackupStale, LabMirrorStale, LabBackupMissing", "a copy's last good backup older than 25 h; none reported in 25 h", "critical, warning"],
      ["LabBackupDrillFailed", "the last restore did not give back every file of live", "critical"],
      ["Watchdog", "always: the path Prometheus to Alertmanager works", "none"]],
      repo("nix/ops.nix, docs/SLO.md, docs/RUNBOOK.md")},
    D.P{"Drill 8: the cache's backend is stopped (Garage, by default). The probe fails, `LabCacheDown` fires in Alertmanager; it is started, the alert resolves. Below: Alertmanager before, during and after (`lab-alerts` on monitor), and the probes."},
    D.Pre{Dr.d9()},
    D.Pre{Dr.grafana()},
    D.Claim{D.KMeasured{}, "How long the alert took to fire and to resolve is in the run's times (slide 8, the `alert` row).", run(Dr.when())},
    D.Claim{D.KDecided{}, "Alertmanager's one receiver is `null`, as on xty: the alerts are read from its API (`lab-alerts`). A real receiver replaces it; nothing in the lab may reach outside olimpo.", repo("nix/ops.nix")}]}

def s.backups() -> D.Slide:
  D.Slide{"Backups", "restic, a restore drill on every run, a mirror, and a forge brought back", [
    D.P{"The VMs that keep state are declared in `infra/topology.nix`: forge (its git: every release's pins) and cache (the channel's history). `backup` pulls both, takes one restic snapshot, restores it and compares every file with live (`lab-fingerprint`: sha256 of each file), copies every snapshot the mirror on `monitor` lacks, and writes its times and verdict for Prometheus. directo's backup laws come along with their proofs: the mirror catches up after a copy, a copy never makes it staler, pruning never forgets the last good snapshot. A restore never overwrites live."},
    D.Pre{Dr.backup()},
    D.P{"Drill 6: a restore of the channel, which is still there, is refused before anything is touched."},
    D.Pre{Dr.d7()},
    D.P{"Drill 7: forge's repository is deleted. ci can no longer clone; `crl restore` brings it back from the newest snapshot, owned by `git`, compared file by file; ci clones again and the history is the same, commit for commit (the test asserts it)."},
    D.Pre{Dr.d8()},
    D.Claim{D.KMeasured{}, "The restore's time, from the repository gone to forge serving again, is the run's `rto` row (slide 8).", run(Dr.when())},
    D.Claim{D.KProved{}, "copy_catches_up, copy_keeps, prune_fresh hold for every snapshot list, bound and n; drill_empty_live_fails: a backup of nothing is not a good restore.", repo("OPS_LAWS.bend, OPS_PROOF.bend")}]}

def gates.head() -> List<&2, String>:
  ["gate", "what it checks", "its must-fail test"]

def s.gates() -> D.Slide:
  D.Slide{"The gates", "Every check, and the test that proves it can fail", [
    D.P{"directo's rule: a gate that has never failed proves nothing. Each check below is a flake check (`nix run .#gates` runs them all on olimpo; no CI service, the lab's rule is no remote server). The facts are read off the VMs as the test builds them (`nix/facts.nix`): monitor's own scrape targets and alert rules, backup's own config, the runbook's sections."},
    D.Tbl{gates.head(), [
      ["proofs", "the 47 release laws, --verdict", "release-must-fail: spec/FALSE.bend (13.5 on R575 as minor) is refused, naming it"],
      ["ops-proofs", "the 26 laws of running the lab, --verdict", "spec-must-fail: OPS_FALSE.bend (a restore that lost a file passes) is refused"],
      ["ops", "the lab as built: every VM scraped and nothing else, every VM with state backed up, the copies placed right, every alert in the runbook", "ops-must-fail: bad facts fail; ops-bad-named: exactly these five failures, in order"],
      ["pins", "the committed pins are what `crl pins` writes from NVIDIA's manifests", ""],
      ["lawcode, deck, www", "every law's code on slide 7 is current; the deck's own laws; the page builds", ""],
      ["cache-s3, cache-files, cache-harmonia", "each backend of the cache alone: three VMs, the same test", "a client trusting another key refuses the path"],
      ["lab", "the nine VMs and every drill (slow under TCG)", "each drill is a must-fail"]],
      repo("flake.nix, spec/OpsCheck.bend, spec/OpsBad.bend, spec/OPS_FALSE.bend")},
    D.Pre{"# spec/OpsBad.bend: forge unscraped and a 'gpu' target, the channel out of the backup,\n# the mirror moved onto forge, an alert with no runbook section. The rules say:\n\"monitor: not scraped: forge\",\n\"monitor: scrapes no VM: gpu\",\n\"backups: state not backed up: cache\",\n\"backups: copy on a VM whose state it keeps: forge\",\n\"alerts: no runbook section for LabGpuHot\""},
    D.Claim{D.KTested{}, "ops, ops-must-fail, ops-bad-named, ops-proofs, spec-must-fail and release-must-fail all built green on olimpo: the good facts pass, the bad facts fail with exactly the five failures above, both false laws are refused.", repo("flake.nix; nix run .#gates on olimpo, 2026-12-05")}]}

def gpu.head() -> List<&2, String>:
  ["box, its driver", "CUDA", "fit, by `compat`", "probe-sass", "probe-ptx", "ana's bang-gemm", "ana's bang-glascan"]

def s.gpu() -> D.Slide:
  D.Slide{"On a GPU", "The driver rules of slide 6, on two rented boxes", [
    D.P{"The lab's VMs have no GPU, so one stage runs outside them. `compat` itself picks two boxes from the offers: one whose driver must run 13.4 in full and 13.5 only as minor, and one whose driver must refuse both. Each box gets four programs for each toolkit, built on olimpo from the lab's own toolkits: `probe-sass` (SASS for the GPU, no PTX), `probe-ptx` (PTX only, so the driver must JIT-compile it), and ana's two GPU tests, whose kernels that toolkit's NVRTC compiles on the box. `gpu/box.sh` writes what happened, one row a line; `spec/Gpu.bend` says what each program must do for that fit, and judges the rows."},
    D.Tbl{gpu.head(), [
      ["A: Quadro RTX 8000, 615.71.10", "13.4.3", "full", "ran", "ran", "ran, bit for bit", "FAIL: ran, wrong answer"],
      ["A", "13.5.0", "minor", "ran", "refused at launch", "ran, bit for bit", "FAIL: ran, wrong answer"],
      ["B: GeForce RTX 3060, 550.144.03", "13.4.3", "refused", "refused", "refused", "died, exit 139", "died, exit 139"],
      ["B", "13.5.0", "refused", "refused", "refused", "died, exit 139", "died, exit 139"]],
      gpu.src("A.tsv, B.tsv, A.verdict, B.verdict")},
    D.Claim{D.KMeasured{}, "14 of the 16 are what the rules say. On driver 615.71.10 (R615, CUDA 13.4's own) 13.4.3 is full, and its SASS and its PTX both ran with every cell right; 13.5.0 is minor, its SASS ran and its PTX was refused at launch with cudaErrorUnsupportedPtxVersion: the rule of slide 6 (ship SASS, newer PTX can't be JIT-compiled), on hardware. On driver 550.144.03, older than 580.65.06, both probes of both toolkits stopped at the first call with cudaErrorInsufficientDriver.", gpu.src("A.tsv, B.tsv")},
    D.Claim{D.KOpen{}, "The 2 that fail: ana's bang-glascan compiles and runs on box A with both NVRTCs, and its answer differs from its CPU definition: first differing cell 1048849 of 1310720, the same for 1, 8 and 64 leaves. The commit that added the stage notes the same cell in ana's own run of 11-18, so it is taken as ana's bug and not the driver's; that was not rechecked, and the cause is not found.", gpu.src("A.tsv, rows bang-glascan fail; commit dac7450")},
    D.Claim{D.KOpen{}, "On box B ana's four binaries died with exit 139 (a segfault) before any kernel. The judge counts that as refused, which is what the rules ask of that driver, but it is not a clean refusal: the probes name the error, ana's binaries do not.", gpu.src("B.tsv, rows bang-gemm and bang-glascan")},
    D.Claim{D.KDone{}, "Rented for the run only: vast instances 64275911 (A) and 64275910 (B), at $0.338 an hour for the two, from 11:59:08 to 12:01:55 on 2026-12-05. `gpu/rent.sh` rents, uploads, runs `gpu/box.sh` and destroys each box as its report comes back; the log has both destroys.", gpu.src("rent.log")},
    D.Claim{D.KDecided{}, "\"Do rent for two hours max on the smallest and cheapest gpu rented box (but still better than my local olimpo gpu) that does the job. Also rent for the least amount of time possible (so have everything ready and checked).\"", "the owner, 2026-12-05"}]}

def s.limits() -> D.Slide:
  D.Slide{"Limits", "What this lab is not", [
    D.Ul{[
      "No GPU in the lab: in the client VM the sample compiles to SASS and starts, but no kernel runs. The GPU stage (slide 15) is one run on two rented boxes: two drivers of NVIDIA's many, one GPU each, under three minutes. It is not a matrix, and it is not part of `nix flake check`.",
      "ana's bang-glascan answers wrong on the GPU under both toolkits, and nobody has found why; on a driver too old, ana's binaries die (exit 139) where they should refuse.",
      "No KVM: QEMU emulates (olimpo's SVM is off in the BIOS). Every time on these slides is the slow case.",
      "The builders evaluate the lab's own `nix/build.nix` against a pinned nixpkgs with the forge's pins, not a nixpkgs PR branch: the toolkit is the lab's small derivation, not `cudaPackages`.",
      "Six packages of NVIDIA's ~40 per release; no cuDNN or TensorRT yet (their manifests are the same shape: `redistrib_9.27.0.json`, `redistrib_11.4.0.json` in nixpkgs).",
      "The lab's keys are made at build time and are not secret: a lab key, never used elsewhere. The same for the restic password and Grafana's secret key.",
      "Grafana lives inside the lab: it is reached from the lab's REPL (`nix run .#lab`), not published. The deck shows what its API answered in the run, not a screenshot.",
      "The backups are a primary and a mirror on two VMs of one host: a 3-2-1 rule needs a copy off olimpo, which the lab's no-remote rule leaves out."]},
    D.Claim{D.KLead{}, "Next: cuDNN and TensorRT through the same cycle, with their own compatibility rows; the missing-library drill; the same cycle against nixpkgs' own `cudaPackages`, as a PR branch would be; KVM.", repo("PLAN.md")}]}

def s.colophon() -> D.Slide:
  D.Slide{"This deck", "Made with bend-frp", [
    D.P{"The slides are data in Bend (`deck/Deck.bend`); bend-frp runs the page; the navigation is a small pure machine (`Nav.bend`), the same as directo-devops.hhefesto.dev's. The drills' outputs are copied from the lab's run (`deck/Drills.bend`). Each law's code is generated from the lab's sources (`deck/lawcode.sh`), and `nix flake check` fails while it is out of date."},
    D.Links{[D.Link{"github.com/hhefesto/cuda-release-lab", "https://github.com/hhefesto/cuda-release-lab"}, D.Link{"directo-devops.hhefesto.dev (the same kind of deck, for directo's infrastructure)", "https://directo-devops.hhefesto.dev/"}]},
    D.Claim{D.KProved{}, "The deck's own laws: moving never changes the number of slides, next then back returns where you were, the keys and addresses mean what this page says, every claim, table, card and animation names a source, and every animation can be drawn. `bend PROOF.bend --verdict` in deck/ prints ALL PROOFS CHECK.", repo("deck/LAWS.bend, deck/PROOF.bend")}]}

def deck() -> List<&2, D.Slide>:
  [s.title(), s.job(), s.flow(), s.topology(), s.package(), s.compat(), s.laws(), s.run(), s.drills(), s.drills2(), s.cache(), s.ops(), s.backups(), s.gates(), s.gpu(), s.limits(), s.colophon()]

# How many slides, less one: the position a deck starts at is N.start of it.
def last() -> Nat:
  Nat.sub(List.length(&2, D.Slide, deck()), 1n)

# What the release pipeline does, as laws. PROOF.bend proves each one; a
# law that turns out false is reported, not reworded. Versions, drivers and
# hashes here are NVIDIA's own, from its redistrib manifests.

import Base
import ./spec/Release.bend as R

# Versions order as numbers, part by part
# ---------------------------------------

law cuda_13_5_after_13_4:
  {R.ver.order("13.4.92", "13.5.37") == LT{} : Cmp}

# not as text: "13.10" sorts before "13.9" as text, after it as a version
law ten_after_nine:
  {R.ver.order("13.10.0", "13.9.9") == GT{} : Cmp}

law missing_part_is_zero:
  {R.ver.order("13.5", "13.5.0") == EQ{} : Cmp}

law driver_order:
  {R.ver.order("580.65.06", "580.126.20") == LT{} : Cmp}

law not_a_version:
  {R.ver.valid("13.x") == False{} : Bool}

law empty_part_not_a_version:
  {R.ver.valid("13..5") == False{} : Bool}

# A toolkit on a driver (NVIDIA's CUDA Compatibility guide)
# ---------------------------------------------------------

# CUDA 13.5's own driver: every feature
law own_driver_full:
  {R.fit.tag(R.compat("13.5.37", "620.70.06")) == "full" : String}

law newer_driver_full:
  {R.fit.tag(R.compat("13.4.92", "620.70.06")) == "full" : String}

# an R580 driver runs 13.5 under minor version compatibility only
law r580_runs_13_5_minor:
  {R.fit.tag(R.compat("13.5.37", "580.95.05")) == "minor" : String}

# R575 is a 12.x driver: no 13.x on it
law r575_refuses_13:
  {R.fit.tag(R.compat("13.5.37", "575.57.08")) == "refused" : String}

law r575_runs_12_minor:
  {R.fit.tag(R.compat("12.9.86", "575.57.08")) == "minor" : String}

law unknown_major_refused:
  {R.fit.tag(R.compat("14.0.0", "700.10.01")) == "refused" : String}

law garbage_driver_refused:
  {R.fit.tag(R.compat("13.5.37", "latest")) == "refused" : String}

# What a new manifest changes
# ---------------------------

def old13_4() -> R.Manifest:
  R.man.parse("release\t13.4.3\t2026-10-13\npkg\tcuda_nvcc\t13.4.92\tn4\tx\t1\npkg\tcuda_cudart\t13.4.92\tc4\ty\t2\npkg\tcuda_gone\t1.0\tg\tz\t3\n")

def new13_5() -> R.Manifest:
  R.man.parse("release\t13.5.0\t2026-11-04\npkg\tcuda_nvcc\t13.5.37\tn5\tx\t1\npkg\tcuda_cudart\t13.4.92\tc4\ty\t2\npkg\tlibnvvm\t13.5.37\tv5\tw\t4\n")

law manifest_read:
  {R.man.release(new13_5()) == "13.5.0" : String}

law changes_13_4_to_13_5:
  {R.changes.show(R.changes(old13_4(), new13_5())) ==
    [ "bumped  cuda_nvcc 13.4.92 -> 13.5.37"
    , "kept    cuda_cudart 13.4.92"
    , "added   libnvvm 13.5.37"
    , "dropped cuda_gone 1.0" ] : List<&2, String>}

# a manifest that takes a package back is seen
law back_is_seen:
  {R.changes.backs(R.changes(new13_5(), old13_4())) ==
    [True{}, False{}, False{}, False{}] : List<&2, Bool>}

# Tarballs against their manifest
# -------------------------------

def one() -> R.Manifest:
  R.man.parse("release\t13.5.0\td\npkg\tcuda_crt\t13.5.37\tcuda_crt/a.tar.xz\t0123456789012345678901234567890123456789012345678901234567890123\t9\n")

law right_hash_passes:
  {R.verify(one(), "0123456789012345678901234567890123456789012345678901234567890123  cuda_crt/a.tar.xz\n") ==
    [R.Ok{"sha256 cuda_crt"}] : List<&2, R.Gate>}

law wrong_hash_fails:
  {R.gates.why(R.verify(one(), "ffff456789012345678901234567890123456789012345678901234567890123  cuda_crt/a.tar.xz\n")) ==
    ["sha256 cuda_crt: the manifest says 0123456789012345678901234567890123456789012345678901234567890123, the file is ffff456789012345678901234567890123456789012345678901234567890123"] : List<&2, String>}

law missing_file_fails:
  {R.gates.why(R.verify(one(), "")) == ["sha256 cuda_crt: not on the mirror"] : List<&2, String>}

# Reproducibility
# ---------------

law same_nar_reproducible:
  {R.repro("cuda_nvcc", "sha256-a", "sha256-a") == R.Ok{"reproducible cuda_nvcc"} : R.Gate}

law no_nar_not:
  {R.gates.why([R.repro("cuda_nvcc", "", "sha256-a")]) == ["reproducible cuda_nvcc: no NAR hash from build1"] : List<&2, String>}

law nvcc_of_manifest:
  {R.man.version("cuda_nvcc", new13_5()) == "13.5.37" : String}

law different_nar_not:
  {R.gates.why([R.repro("cuda_nvcc", "sha256-a", "sha256-b")]) ==
    ["reproducible cuda_nvcc: build1 gave sha256-a, build2 gave sha256-b"] : List<&2, String>}

# The client takes only signed paths
# ----------------------------------

# for every list of trusted keys, an unsigned path is refused
law unsigned_refused:
  for ks: List<&2, String>
  {R.accept(None{}, ks) == False{} : Bool}

law trusted_key_accepted:
  {R.accept(Some{"lab-cache-1"}, ["lab-cache-1"]) == True{} : Bool}

law other_key_refused:
  {R.accept(Some{"cache.nixos.org-1"}, ["lab-cache-1"]) == False{} : Bool}

# Nothing unfree reaches a public cache
# -------------------------------------

# for every list of unfree paths, an empty closure may go
law empty_closure_public:
  for u: List<&2, String>
  {R.publish(u, []) == R.Ok{"public: nothing unfree in the closure"} : R.Gate}

law free_closure_public:
  {R.publish(["/nix/store/b-cuda_nvcc"], ["/nix/store/a-crl", "/nix/store/c-glibc"]) ==
    R.Ok{"public: nothing unfree in the closure"} : R.Gate}

law unfree_closure_stays:
  {R.gates.why([R.publish(["/nix/store/b-cuda_nvcc"], ["/nix/store/a-crl", "/nix/store/b-cuda_nvcc"])]) ==
    ["public: unfree, stays in the lab: /nix/store/b-cuda_nvcc"] : List<&2, String>}

# The channel
# -----------

# for every gate name, reason, other gates and versions: a failed first gate
# holds the release
law failed_gate_holds:
  for n: String
  for w: String
  for gs: List<&2, R.Gate>
  for cur: String
  for new: String
  {R.move.is_hold(R.promote(R.Bad{n, w} <> gs, cur, new)) == True{} : Bool}

law all_pass_newer_promotes:
  {R.promote([R.Ok{"sha256"}, R.Ok{"build"}, R.Ok{"nvcc sample"}], "13.4.3", "13.5.0") == R.Promote{"13.5.0"} : R.Move}

law same_release_holds:
  {R.promote([R.Ok{"build"}], "13.5.0", "13.5.0") ==
    R.Hold{["channel: 13.5.0 is not newer than the channel's 13.5.0"]} : R.Move}

law older_release_holds:
  {R.move.is_hold(R.promote([R.Ok{"build"}], "13.5.0", "13.4.3")) == True{} : Bool}

law first_release_promotes:
  {R.promote([], "", "13.4.3") == R.Promote{"13.4.3"} : R.Move}

law every_failure_named:
  {R.promote([R.Bad{"sha256 cuda_nvcc", "not on the mirror"}, R.Ok{"build"}, R.Bad{"nvcc sample", "exit 1"}], "13.4.3", "13.5.0") ==
    R.Hold{["sha256 cuda_nvcc: not on the mirror", "nvcc sample: exit 1"]} : R.Move}

law rollback_to_previous:
  {R.rollback(["13.5.0", "13.4.3", "13.3.1"]) == R.Rollback{"13.4.3"} : R.Move}

# The lab's text
# --------------

law newest_in_index:
  {R.newest(["13.4.3", "13.5.0", "13.3.1", "", "README"]) == "13.5.0" : String}

law newest_of_nothing:
  {R.newest([""]) == "" : String}

law conf_value:
  {R.conf.get("pkgs", ["redist http://redist", "pkgs  cccl cuda_nvcc"]) == "cccl cuda_nvcc" : String}

law history_versions:
  {R.hist.versions(["13.5.0 /nix/store/a", "13.4.3 /nix/store/b"]) == ["13.5.0", "13.4.3"] : List<&2, String>}

law sums_with_full_paths:
  {R.verify(one(), "0123456789012345678901234567890123456789012345678901234567890123  /var/lib/lab/dl/cuda_crt/a.tar.xz\n") ==
    [R.Ok{"sha256 cuda_crt"}] : List<&2, R.Gate>}

law failed_run_gate:
  {R.gate.of("build1", 1, "error: hash mismatch\n") == R.Bad{"build1", "exit 1: error: hash mismatch"} : R.Gate}

law signer_of_path_info:
  {R.signer("/nix/store/abc-cuda-lab-toolkit-13.5.0\tlab-cache-1:AAAA==\n") == "lab-cache-1" : String}

law unsigned_path_info:
  {R.signed.by(R.signer("/nix/store/abc-cuda-lab-toolkit-13.5.0\n")) == None{} : Maybe<&2, String>}

law out_path_is_last_line:
  {R.last.line("/nix/store/abc-x.drv\n/nix/store/def-cuda-lab-toolkit-13.5.0\n\n") == "/nix/store/def-cuda-lab-toolkit-13.5.0" : String}

law what_nix_will_build:
  {R.line.with("will be built", String.lines("lab-build: toolkit\nthis derivation will be built:\n  /nix/store/x.drv\n")) == "this derivation will be built:" : String}

law no_rollback_from_first:
  {R.move.is_hold(R.rollback(["13.4.3"])) == True{} : Bool}

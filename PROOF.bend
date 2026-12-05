# The proofs of LAWS.bend. Nothing here is trusted: `bend PROOF.bend` checks
# every def, and `--verdict` again with BendTT's kernel. Every law here
# holds by computation: each def is reflexivity ({==}), checked by running
# both sides.

import Base
import ./spec/Release.bend as R
import ./LAWS.bend as Laws

def Laws.cuda_13_5_after_13_4():
  {==}

def Laws.ten_after_nine():
  {==}

def Laws.missing_part_is_zero():
  {==}

def Laws.driver_order():
  {==}

def Laws.not_a_version():
  {==}

def Laws.empty_part_not_a_version():
  {==}

def Laws.own_driver_full():
  {==}

def Laws.newer_driver_full():
  {==}

def Laws.r580_runs_13_5_minor():
  {==}

def Laws.r575_refuses_13():
  {==}

def Laws.r575_runs_12_minor():
  {==}

def Laws.unknown_major_refused():
  {==}

def Laws.garbage_driver_refused():
  {==}

def Laws.manifest_read():
  {==}

def Laws.changes_13_4_to_13_5():
  {==}

def Laws.back_is_seen():
  {==}

def Laws.right_hash_passes():
  {==}

def Laws.wrong_hash_fails():
  {==}

def Laws.missing_file_fails():
  {==}

def Laws.same_nar_reproducible():
  {==}

def Laws.no_nar_not():
  {==}

def Laws.nvcc_of_manifest():
  {==}

def Laws.different_nar_not():
  {==}

def Laws.unsigned_refused(ks):
  {==}

def Laws.trusted_key_accepted():
  {==}

def Laws.other_key_refused():
  {==}

def Laws.empty_closure_public(u):
  {==}

def Laws.free_closure_public():
  {==}

def Laws.unfree_closure_stays():
  {==}

def Laws.failed_gate_holds(n, w, gs, cur, new):
  {==}

def Laws.all_pass_newer_promotes():
  {==}

def Laws.same_release_holds():
  {==}

def Laws.older_release_holds():
  {==}

def Laws.first_release_promotes():
  {==}

def Laws.every_failure_named():
  {==}

def Laws.rollback_to_previous():
  {==}

def Laws.newest_in_index():
  {==}

def Laws.newest_of_nothing():
  {==}

def Laws.conf_value():
  {==}

def Laws.history_versions():
  {==}

def Laws.sums_with_full_paths():
  {==}

def Laws.failed_run_gate():
  {==}

def Laws.signer_of_path_info():
  {==}

def Laws.unsigned_path_info():
  {==}

def Laws.out_path_is_last_line():
  {==}

def Laws.what_nix_will_build():
  {==}

def Laws.no_rollback_from_first():
  {==}


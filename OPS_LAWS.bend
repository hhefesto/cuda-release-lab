# What running the lab promises (spec/Ops.bend): its checks, its backups and
# their drill. OPS_PROOF.bend proves each one; a law that turns out false is
# reported, not reworded. The universal laws (every `for`) are directo's
# (~/src/directo/spec/LAWS.bend), carried over with their proofs; the rest
# are computed on the lab's own names.

import Base
import ./spec/Release.bend as R
import ./spec/Ops.bend as O

# A check means the list of its failures, and building checks is a monoid
# homomorphism onto lists (Both is ++, Pass is [])
# -------------------------------------------------------------------------

law check_pass:
  for +f: O.Facts
  {O.Check.run(O.Pass{}, f) == [] : List<&2, String>}

law check_both:
  for -a: O.Check
  for -b: O.Check
  for +f: O.Facts
  {O.Check.run(O.Both{a, b}, f) == O.Nm.app(O.Check.run(a, f), O.Check.run(b, f)) : List<&2, String>}

law check_assoc:
  for a: O.Check
  for -b: O.Check
  for -c: O.Check
  for +f: O.Facts
  {O.Check.run(O.Both{O.Both{a, b}, c}, f) == O.Check.run(O.Both{a, O.Both{b, c}}, f) : List<&2, String>}

law check_unit:
  for a: O.Check
  for +f: O.Facts
  {O.Check.run(O.Both{a, O.Pass{}}, f) == O.Check.run(a, f) : List<&2, String>}

# the lab passes both checks iff it passes each
law passes_both:
  for a: O.Check
  for -b: O.Check
  for +f: O.Facts
  {O.Check.passes(O.Both{a, b}, f) == Bool.and(O.Check.passes(a, f), O.Check.passes(b, f)) : Bool}

# The rules name what broke
# -------------------------

# a VM Prometheus does not scrape, and a target that is no VM
law unscraped_named:
  {O.Check.run(O.One{O.Scraped{}}, O.Facts{[O.Vm{"forge", True{}}, O.Vm{"ci", False{}}], ["ci", "gpu"], [], [], [], []}) == [
    "monitor: not scraped: forge",
    "monitor: scrapes no VM: gpu"] : List<&2, String>}

# forge's git not backed up, and a pull from a VM with nothing to keep
law sources_named:
  {O.Check.run(O.One{O.Sources{}}, O.Facts{[O.Vm{"forge", True{}}, O.Vm{"ci", False{}}], [], ["ci"], [], [], []}) == [
    "backups: state not backed up: forge",
    "backups: pulls from a VM with no state: ci"] : List<&2, String>}

# both copies on forge, the VM they back up, and no mirror
law copies_named:
  {O.Check.run(O.One{O.Copies{}}, O.Facts{[O.Vm{"forge", True{}}], [], [], [O.Copy{"forge", "primary"}, O.Copy{"forge", "primary"}], [], []}) == [
    "backups: copy on a VM whose state it keeps: forge",
    "backups: copy on a VM whose state it keeps: forge",
    "backups: two copies on one VM: forge",
    "backups: no copy that is the mirror"] : List<&2, String>}

# an alert the runbook does not explain
law runbook_named:
  {O.Check.run(O.One{O.Runbook{}}, O.Facts{[], [], [], [], ["LabCacheDown", "LabForgeDown"], ["LabCacheDown"]}) == [
    "alerts: no runbook section for LabForgeDown"] : List<&2, String>}

# Backups: more snapshots can only help, and every source must be held
# --------------------------------------------------------------------

law fresh_app:
  for +max: Nat
  for +ps: List<&2, String>
  for ss: List<&2, O.Snap>
  for -ts: List<&2, O.Snap>
  {O.Bk.fresh(max, ps, O.Bk.app(ss, ts)) == Bool.or(O.Bk.fresh(max, ps, ss), O.Bk.fresh(max, ps, ts)) : Bool}

law covers_app:
  for +have: List<&2, String>
  for ps: List<&2, String>
  for -qs: List<&2, String>
  {O.Bk.covers(have, O.Nm.app(ps, qs)) == Bool.and(O.Bk.covers(have, ps), O.Bk.covers(have, qs)) : Bool}

# Two copies: redundant means both are fresh, each within its own bound
law redundant_both:
  for +pmax: Nat
  for +mmax: Nat
  for +ps: List<&2, String>
  for p: List<&2, O.Snap>
  for m: List<&2, O.Snap>
  {O.Bk.redundant(pmax, mmax, ps, p, m) == Bool.and(O.Bk.fresh(pmax, ps, p), O.Bk.fresh(mmax, ps, m)) : Bool}

# the mirror catches up: after a copy, if the primary is fresh, so is the
# mirror, whatever it held before
law copy_catches_up:
  for +max: Nat
  for +ps: List<&2, String>
  for +p: List<&2, O.Snap>
  for +m: List<&2, O.Snap>
  {Bool.or(Bool.not(O.Bk.fresh(max, ps, p)), O.Bk.fresh(max, ps, O.Bk.copy(p, m))) == True{} : Bool}

# and a copy never makes the mirror less fresh
law copy_keeps:
  for +max: Nat
  for +ps: List<&2, String>
  for +p: List<&2, O.Snap>
  for +m: List<&2, O.Snap>
  {Bool.or(Bool.not(O.Bk.fresh(max, ps, m)), O.Bk.fresh(max, ps, O.Bk.copy(p, m))) == True{} : Bool}

# Retention: pruning never changes whether the repo is fresh, whatever n is
# (n = 0 included): the last good snapshot is never forgotten
law prune_fresh:
  for +max: Nat
  for +ps: List<&2, String>
  for n: Nat
  for ss: List<&2, O.Snap>
  {O.Bk.fresh(max, ps, O.Bk.prune(max, ps, n, ss)) == O.Bk.fresh(max, ps, ss) : Bool}

# a snapshot that lacks one source is no backup of the lab, however young
law partial_not_fresh:
  {O.Bk.fresh(25n, ["forge", "cache"], [O.Snap{1n, ["forge"]}]) == False{} : Bool}

# The restore drill
# -----------------

law drill_same_passes:
  {O.drill("forge", ["9f2c  ./HEAD", "77ab  ./config"], ["9f2c  ./HEAD", "77ab  ./config"]) == R.Ok{"restore forge: every file the same as live (2 files)"} : R.Gate}

law drill_differs_fails:
  {O.drill("forge", ["9f2c  ./HEAD", "77ab  ./config"], ["9f2c  ./HEAD", "0000  ./config"]) == R.Bad{"restore forge", "differs from live: live 77ab  ./config, restored 0000  ./config"} : R.Gate}

law drill_missing_fails:
  {O.drill("cache", ["5e1d  ./history"], []) == R.Bad{"restore cache", "differs from live: missing 5e1d  ./history"} : R.Gate}

# a backup of nothing restores "the same" nothing: refused
law drill_empty_live_fails:
  {O.drill("forge", [], []) == R.Bad{"restore forge", "live has no files: nothing to compare against"} : R.Gate}

# What the backup tells Prometheus
# --------------------------------

law metric_line:
  {O.metric("lab_backup_drill_ok", "", "1") == "lab_backup_drill_ok 1" : String}

# a copy that succeeds takes now; read back, it is now
law metrics_read_back:
  {O.last.of("primary", String.lines(O.metrics("1764950000", True{}, True{}, True{}, "0", "0"))) == "1764950000" : String}

# a copy that fails keeps its last success, so the alert sees it age
law failed_mirror_keeps_last:
  {O.last.of("mirror", String.lines(O.metrics("1764950000", True{}, False{}, True{}, "0", "1764900000"))) == "1764900000" : String}

# A source's parts, and where a restore puts it back
# --------------------------------------------------

law source_parts:
  {[O.src.host("forge:/srv/git/lab.git:git"), O.src.dir("forge:/srv/git/lab.git:git"), O.src.owner("forge:/srv/git/lab.git:git"), O.src.owner("cache:/var/www/channel")] == ["forge", "/srv/git/lab.git", "git", ""] : List<&2, String>}

law source_of_host:
  {O.src.of("cache", ["forge:/srv/git/lab.git:git", "cache:/var/www/channel"]) == "cache:/var/www/channel" : String}

law restore_lands_in_parent:
  {[O.dir.name("/srv/git/lab.git"), O.base.name("/srv/git/lab.git"), O.dir.name("/top")] == ["/srv/git", "lab.git", "/"] : List<&2, String>}

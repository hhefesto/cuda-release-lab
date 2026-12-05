# What running the lab means: its monitoring, its backups and their drill.
# The same design as directo's infra spec (~/src/directo/spec/Model.bend):
# each thing gets a meaning first, every operation is defined by what it
# does to that meaning, OPS_LAWS.bend states what must hold and
# OPS_PROOF.bend proves it. Check.bend checks the facts nix/facts.nix pulls
# out of the flake (the VMs as built, the monitor's own config, the backup's
# own config, the runbook) against the rules below.
#
#   rules     the facts -> the list of failures, each naming its rule and
#             machine; a check built from rules is a monoid homomorphism
#             onto lists (Both is ++, Pass is [])
#   backups   fresh iff some snapshot young enough holds every source; the
#             mirror's copy is the primary's snapshots added to its own;
#             pruning keeps the newest n and every good one
#   drill     a restore is good iff its fingerprint (every file's sha256)
#             equals live's, and live's is not empty
#
# The proofs cover these meanings and the facts handed to them. The Nix that
# pulls the facts out of the flake is trusted, not verified.

import Base
import ./Release.bend as R

# Names
# -----

def Nm.elem(+x: String, ys: List<&2, String>) -> Bool:
  match ys:
    case Nil{}:
      False{}
    case Con{h, t}:
      Bool.or(String.eq(x, h), Nm.elem(x, t))

def Nm.is_nil(xs: List<&2, String>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case Con{h, t}:
      False{}

def Nm.app(xs: List<&2, String>, ys: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      ys
    case Con{h, t}:
      h <> Nm.app(t, ys)

# x in front of r when hit, else r
def Nm.put(hit: Bool, x: String, r: List<&2, String>) -> List<&2, String>:
  match hit:
    case True{}:
      x <> r
    case False{}:
      r

# the names of xs that are in ys
def Nm.inter(xs: List<&2, String>, +ys: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      []
    case Con{+x, t}:
      Nm.put(Nm.elem(x, ys), x, Nm.inter(t, ys))

# the names of xs that are not in ys
def Nm.minus(xs: List<&2, String>, +ys: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      []
    case Con{+x, t}:
      Nm.put(Bool.not(Nm.elem(x, ys)), x, Nm.minus(t, ys))

# each name of xs prefixed by tag (what a rule reports)
def Nm.tag(+tag: String, xs: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      []
    case Con{x, t}:
      (tag ++ x) <> Nm.tag(tag, t)

# the names that occur twice or more in xs (each repeat once per extra copy)
def Nm.dups(xs: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      []
    case Con{+x, +t}:
      Nm.put(Nm.elem(x, t), x, Nm.dups(t))

# two lists of lines, the same
def Nm.eq(xs: List<&2, String>, ys: List<&2, String>) -> Bool:
  match xs ys:
    case Nil{} Nil{}:
      True{}
    case Con{x, xt} Con{y, yt}:
      Bool.and(String.eq(x, y), Nm.eq(xt, yt))
    case _ _:
      False{}

# Facts: what nix/facts.nix pulls out of the flake
# ------------------------------------------------

# a VM of infra/topology.nix: its name, and whether it keeps state that is
# not rebuilt from the repository (forge's git, the cache's channel)
type Vm is Data:
  Vm{name: String, state: Bool}

# a backup copy: the VM it is on, and its role ("primary": `backup`, which
# pulls from the VMs with state; "mirror": the copy of the primary)
type Copy is Data:
  Copy{host: String, role: String}

type Facts is Data:
  Facts{
    vms: List<&2, Vm>,
    scraped: List<&2, String>,
    sources: List<&2, String>,
    copies: List<&2, Copy>,
    alerts: List<&2, String>,
    runbook: List<&2, String>
  }

def Vm.names(vs: List<&2, Vm>) -> List<&2, String>:
  match vs:
    case Nil{}:
      []
    case Con{Vm{n, s}, rest}:
      n <> Vm.names(rest)

def Vm.stateful(vs: List<&2, Vm>) -> List<&2, String>:
  match vs:
    case Nil{}:
      []
    case Con{Vm{n, s}, rest}:
      Nm.put(s, n, Vm.stateful(rest))

def Copy.hosts(cs: List<&2, Copy>) -> List<&2, String>:
  match cs:
    case Nil{}:
      []
    case Con{Copy{h, r}, rest}:
      h <> Copy.hosts(rest)

def Copy.roles(cs: List<&2, Copy>) -> List<&2, String>:
  match cs:
    case Nil{}:
      []
    case Con{Copy{h, r}, rest}:
      r <> Copy.roles(rest)

# the roles a backup must have a copy in
def Copy.needed() -> List<&2, String>:
  ["primary", "mirror"]

def Facts.vms(f: Facts) -> List<&2, Vm>:
  match f:
    case Facts{v, s, b, c, a, r}:
      v

def Facts.scraped(f: Facts) -> List<&2, String>:
  match f:
    case Facts{v, s, b, c, a, r}:
      s

def Facts.sources(f: Facts) -> List<&2, String>:
  match f:
    case Facts{v, s, b, c, a, r}:
      b

def Facts.copies(f: Facts) -> List<&2, Copy>:
  match f:
    case Facts{v, s, b, c, a, r}:
      c

def Facts.alerts(f: Facts) -> List<&2, String>:
  match f:
    case Facts{v, s, b, c, a, r}:
      a

def Facts.runbook(f: Facts) -> List<&2, String>:
  match f:
    case Facts{v, s, b, c, a, r}:
      r

# Rules
# -----

type Rule is Data:
  # Prometheus scrapes every VM's node exporter, and nothing that is not a VM
  Scraped{}
  # the backup pulls from exactly the VMs that keep state
  Sources{}
  # the copies: none on a VM whose state they keep, no two on one VM, both
  # a primary and a mirror
  Copies{}
  # every alert has its section in docs/RUNBOOK.md
  Runbook{}

def Rule.run(r: Rule, +f: Facts) -> List<&2, String>:
  match r:
    case Scraped{}:
      Nm.app(
        Nm.tag("monitor: not scraped: ", Nm.minus(Vm.names(Facts.vms(f)), Facts.scraped(f))),
        Nm.tag("monitor: scrapes no VM: ", Nm.minus(Facts.scraped(f), Vm.names(Facts.vms(f)))))
    case Sources{}:
      Nm.app(
        Nm.tag("backups: state not backed up: ", Nm.minus(Vm.stateful(Facts.vms(f)), Facts.sources(f))),
        Nm.tag("backups: pulls from a VM with no state: ", Nm.minus(Facts.sources(f), Vm.stateful(Facts.vms(f)))))
    case Copies{}:
      Nm.app(
        Nm.tag("backups: copy on a VM whose state it keeps: ",
          Nm.inter(Copy.hosts(Facts.copies(f)), Vm.stateful(Facts.vms(f)))),
        Nm.app(
          Nm.tag("backups: two copies on one VM: ", Nm.dups(Copy.hosts(Facts.copies(f)))),
          Nm.tag("backups: no copy that is the ", Nm.minus(Copy.needed(), Copy.roles(Facts.copies(f))))))
    case Runbook{}:
      Nm.tag("alerts: no runbook section for ", Nm.minus(Facts.alerts(f), Facts.runbook(f)))

# a check is built from rules; its meaning is the failures it names
type Check is Data:
  Pass{}
  One{rule: Rule}
  Both{a: Check, b: Check}

def Check.run(c: Check, +f: Facts) -> List<&2, String>:
  match c:
    case Pass{}:
      []
    case One{r}:
      Rule.run(r, f)
    case Both{a, b}:
      Nm.app(Check.run(a, f), Check.run(b, f))

def Check.passes(c: Check, +f: Facts) -> Bool:
  Nm.is_nil(Check.run(c, f))

# every rule: the check nix/facts.nix's facts must pass
def Check.all() -> Check:
  Both{Both{One{Scraped{}}, One{Sources{}}}, Both{One{Copies{}}, One{Runbook{}}}}

# Backups
# -------

# a snapshot: its age in hours, and the sources it holds
type Snap is Data:
  Snap{age: Nat, paths: List<&2, String>}

def Bk.covers(+have: List<&2, String>, ps: List<&2, String>) -> Bool:
  match ps:
    case Nil{}:
      True{}
    case Con{p, rest}:
      Bool.and(Nm.elem(p, have), Bk.covers(have, rest))

def Bk.good(+max: Nat, +ps: List<&2, String>, s: Snap) -> Bool:
  match s:
    case Snap{a, have}:
      Bool.and(Nat.is_le(a, max), Bk.covers(have, ps))

def Bk.app(xs: List<&2, Snap>, ys: List<&2, Snap>) -> List<&2, Snap>:
  match xs:
    case Nil{}:
      ys
    case Con{h, t}:
      h <> Bk.app(t, ys)

def Bk.fresh(+max: Nat, +ps: List<&2, String>, ss: List<&2, Snap>) -> Bool:
  match ss:
    case Nil{}:
      False{}
    case Con{s, rest}:
      Bool.or(Bk.good(max, ps, s), Bk.fresh(max, ps, rest))

# two copies, each young enough within its own bound
def Bk.redundant(+pmax: Nat, +mmax: Nat, +ps: List<&2, String>, p: List<&2, Snap>, m: List<&2, Snap>) -> Bool:
  Bool.and(Bk.fresh(pmax, ps, p), Bk.fresh(mmax, ps, m))

# the mirror after `restic copy` from the primary: its own snapshots, and
# every one of the primary's (restic skips those it has, which changes no
# answer about freshness)
def Bk.copy(p: List<&2, Snap>, m: List<&2, Snap>) -> List<&2, Snap>:
  Bk.app(m, p)

def Bk.keep1(b: Bool, s: Snap, r: List<&2, Snap>) -> List<&2, Snap>:
  match b:
    case True{}:
      s <> r
    case False{}:
      r

# Retention (the snapshots newest first): keep the newest n, and past them
# every snapshot that is still good. Only what is old or incomplete, and not
# among the newest n, is forgotten.
def Bk.prune(+max: Nat, +ps: List<&2, String>, n: Nat, ss: List<&2, Snap>) -> List<&2, Snap>:
  match n ss:
    case 0n Con{+s, rest}:
      Bk.keep1(Bk.good(max, ps, s), s, Bk.prune(max, ps, 0n, rest))
    case 1n+k Con{s, rest}:
      s <> Bk.prune(max, ps, k, rest)
    case _ Nil{}:
      []

# The drill
# ---------

# the first line where two fingerprints part
def Nm.first.diff(xs: List<&2, String>, ys: List<&2, String>) -> String:
  match xs ys:
    case Nil{} Nil{}:
      "(none)"
    case Con{x, xt} Nil{}:
      "missing " ++ x
    case Nil{} Con{y, yt}:
      "extra " ++ y
    case Con{+x, xt} Con{+y, yt}:
      Bool.pick(String, String.eq(x, y), Nm.first.diff(xt, yt), "live " ++ x ++ ", restored " ++ y)

# a restore against live: each is `sha256sum`'s lines for every file of the
# source, sorted (lab-fingerprint). Good iff live has files and they are the
# same, file by file.
def drill(+name: String, live: List<&2, String>, +got: List<&2, String>) -> R.Gate:
  match live:
    case Nil{}:
      R.Bad{"restore " ++ name, "live has no files: nothing to compare against"}
    case Con{+l, +lt}:
      Bool.pick(R.Gate, Nm.eq(l <> lt, got),
        R.Ok{"restore " ++ name ++ ": every file the same as live (" ++ Nat.show(List.length(&2, String, l <> lt)) ++ " files)"},
        R.Bad{"restore " ++ name, "differs from live: " ++ Nm.first.diff(l <> lt, got)})


# Metrics: what the backup tells node_exporter (its textfile collector)
# ---------------------------------------------------------------------

# a gauge line of Prometheus's text format
def metric(+name: String, +labels: String, +v: String) -> String:
  name ++ Bool.pick(String, String.is_empty(labels), "", "{" ++ labels ++ "}") ++ " " ++ v

def ok.num(b: Bool) -> String:
  Bool.pick(String, b, "1", "0")

# the textfile after a backup run at time now (seconds), for each copy that
# succeeded, and the drill's verdict
def metrics(+now: String, +primary: Bool, +mirror: Bool, +drilled: Bool, +last.p: String, +last.m: String) -> String:
  String.join([
    "# HELP lab_backup_last_success_timestamp_seconds When each copy last took a backup that passed.",
    "# TYPE lab_backup_last_success_timestamp_seconds gauge",
    metric("lab_backup_last_success_timestamp_seconds", "copy=\"primary\"", Bool.pick(String, primary, now, last.p)),
    metric("lab_backup_last_success_timestamp_seconds", "copy=\"mirror\"", Bool.pick(String, mirror, now, last.m)),
    "# HELP lab_backup_drill_ok Whether the last restore drill gave back every file of live.",
    "# TYPE lab_backup_drill_ok gauge",
    metric("lab_backup_drill_ok", "", ok.num(drilled)), ""], "\n")

# a copy's last success, read back from the previous textfile ("0" if none)
def last.of(+copy: String, ls: List<&2, String>) -> String:
  match ls:
    case Nil{}:
      "0"
    case Con{+l, t}:
      Bool.pick(String, String.starts_with(l, "lab_backup_last_success_timestamp_seconds{copy=\"" ++ copy ++ "\"} "),
        R.nth(1n, R.words(l)), last.of(copy, t))

# Sources: what the backup pulls, "HOST:DIR:OWNER" (OWNER: who must own DIR
# after a restore; "" for root)
# ---------------------------------------------------------------------------

def src.part(n: Nat, +s: String) -> String:
  R.nth(n, String.split(s, ':'))

def src.host(+s: String) -> String:
  src.part(0n, s)

def src.dir(+s: String) -> String:
  src.part(1n, s)

def src.owner(+s: String) -> String:
  src.part(2n, s)

def src.hosts(ss: List<&2, String>) -> List<&2, String>:
  match ss:
    case Nil{}:
      []
    case Con{+s, t}:
      src.host(s) <> src.hosts(t)

# the source of host h ("" if none)
def src.of(+h: String, ss: List<&2, String>) -> String:
  match ss:
    case Nil{}:
      ""
    case Con{+s, t}:
      Bool.pick(String, String.eq(src.host(s), h), s, src.of(h, t))

# a path's last part
def base.name(+p: String) -> String:
  R.ver.major.of(List.reverse(&2, String, R.nonempty(String.split(p, '/'))))

def dir.drop1(xs: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      []
    case Con{h, t}:
      t

# a path less its last part ("/" for a top-level one)
def dir.name(+p: String) -> String:
  "/" ++ String.join(List.reverse(&2, String, dir.drop1(List.reverse(&2, String, R.nonempty(String.split(p, '/'))))), "/")

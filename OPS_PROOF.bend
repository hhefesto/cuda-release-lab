# The proofs of OPS_LAWS.bend. Nothing here is trusted: `bend OPS_PROOF.bend
# --verdict` checks every def with Bend's checker, then again with the
# BendTT kernel. The universal proofs are directo's
# (~/src/directo/spec/PROOF.bend), on the lab's model; the laws about the
# lab's own names hold by computation ({==}).
#
# A rewrite `%e : P` with e : {a == b} wants P (the goal with `_` where b
# is) and goes on with a there, so each lemma states its simpler side first.

import Base
import ./spec/Release.bend as R
import ./spec/Ops.bend as O
import ./OPS_LAWS.bend as Laws

# Booleans and lists
# ------------------

law L.and_assoc:
  for a: Bool
  for -b: Bool
  for -c: Bool
  {Bool.and(a, Bool.and(b, c)) == Bool.and(Bool.and(a, b), c) : Bool}

def L.and_assoc(a, b, c):
  match a:
    case True{}:
      {==}
    case False{}:
      {==}

law L.or_assoc:
  for a: Bool
  for -b: Bool
  for -c: Bool
  {Bool.or(a, Bool.or(b, c)) == Bool.or(Bool.or(a, b), c) : Bool}

def L.or_assoc(a, b, c):
  match a:
    case True{}:
      {==}
    case False{}:
      {==}

law L.app_assoc:
  for xs: List<&2, String>
  for -ys: List<&2, String>
  for -zs: List<&2, String>
  {O.Nm.app(O.Nm.app(xs, ys), zs) == O.Nm.app(xs, O.Nm.app(ys, zs)) : List<&2, String>}

def L.app_assoc(xs, ys, zs):
  match xs:
    case Nil{}:
      {==}
    case Con{h, t}:
      %L.app_assoc(t, ys, zs) : {h <> O.Nm.app(O.Nm.app(t, ys), zs) == h <> _ : List<&2, String>}
      {==}

law L.app_nil:
  for xs: List<&2, String>
  {O.Nm.app(xs, []) == xs : List<&2, String>}

def L.app_nil(xs):
  match xs:
    case Nil{}:
      {==}
    case Con{h, t}:
      %L.app_nil(t) : {h <> O.Nm.app(t, []) == h <> _ : List<&2, String>}
      {==}

law L.nil_app:
  for xs: List<&2, String>
  for -ys: List<&2, String>
  {O.Nm.is_nil(O.Nm.app(xs, ys)) == Bool.and(O.Nm.is_nil(xs), O.Nm.is_nil(ys)) : Bool}

def L.nil_app(xs, ys):
  match xs:
    case Nil{}:
      {==}
    case Con{h, t}:
      {==}

# Checks
# ------

def Laws.check_pass(f):
  {==}

def Laws.check_both(a, b, f):
  {==}

def Laws.check_assoc(a, b, c, f):
  L.app_assoc(O.Check.run(a, f), O.Check.run(b, f), O.Check.run(c, f))

def Laws.check_unit(a, f):
  L.app_nil(O.Check.run(a, f))

def Laws.passes_both(a, b, f):
  L.nil_app(O.Check.run(a, f), O.Check.run(b, f))

def Laws.unscraped_named():
  {==}

def Laws.sources_named():
  {==}

def Laws.copies_named():
  {==}

def Laws.runbook_named():
  {==}

# Backups
# -------

def Laws.fresh_app(max, ps, ss, ts):
  match ss:
    case Nil{}:
      {==}
    case Con{s, t}:
      %Equal.sym(Bool, O.Bk.fresh(max, ps, O.Bk.app(t, ts)), Bool.or(O.Bk.fresh(max, ps, t), O.Bk.fresh(max, ps, ts)), Laws.fresh_app(max, ps, t, ts)) : {Bool.or(O.Bk.good(max, ps, s), _) == Bool.or(Bool.or(O.Bk.good(max, ps, s), O.Bk.fresh(max, ps, t)), O.Bk.fresh(max, ps, ts)) : Bool}
      L.or_assoc(O.Bk.good(max, ps, s), O.Bk.fresh(max, ps, t), O.Bk.fresh(max, ps, ts))

def Laws.covers_app(have, ps, qs):
  match ps:
    case Nil{}:
      {==}
    case Con{p, rest}:
      %Equal.sym(Bool, O.Bk.covers(have, O.Nm.app(rest, qs)), Bool.and(O.Bk.covers(have, rest), O.Bk.covers(have, qs)), Laws.covers_app(have, rest, qs)) : {Bool.and(O.Nm.elem(p, have), _) == Bool.and(Bool.and(O.Nm.elem(p, have), O.Bk.covers(have, rest)), O.Bk.covers(have, qs)) : Bool}
      L.and_assoc(O.Nm.elem(p, have), O.Bk.covers(have, rest), O.Bk.covers(have, qs))

def Laws.redundant_both(pmax, mmax, ps, p, m):
  {==}

law L.or_not_or:
  for a: Bool
  for c: Bool
  {Bool.or(Bool.not(a), Bool.or(c, a)) == True{} : Bool}

def L.or_not_or(a, c):
  match a:
    case True{}:
      match c:
        case True{}:
          {==}
        case False{}:
          {==}
    case False{}:
      {==}

law L.or_not_or_l:
  for a: Bool
  for c: Bool
  {Bool.or(Bool.not(a), Bool.or(a, c)) == True{} : Bool}

def L.or_not_or_l(a, c):
  match a:
    case True{}:
      {==}
    case False{}:
      {==}

def Laws.copy_catches_up(max, ps, p, m):
  %Equal.sym(Bool, O.Bk.fresh(max, ps, O.Bk.app(m, p)), Bool.or(O.Bk.fresh(max, ps, m), O.Bk.fresh(max, ps, p)), Laws.fresh_app(max, ps, m, p)) : {Bool.or(Bool.not(O.Bk.fresh(max, ps, p)), _) == True{} : Bool}
  L.or_not_or(O.Bk.fresh(max, ps, p), O.Bk.fresh(max, ps, m))

def Laws.copy_keeps(max, ps, p, m):
  %Equal.sym(Bool, O.Bk.fresh(max, ps, O.Bk.app(m, p)), Bool.or(O.Bk.fresh(max, ps, m), O.Bk.fresh(max, ps, p)), Laws.fresh_app(max, ps, m, p)) : {Bool.or(Bool.not(O.Bk.fresh(max, ps, m)), _) == True{} : Bool}
  L.or_not_or_l(O.Bk.fresh(max, ps, m), O.Bk.fresh(max, ps, p))

# Retention
# ---------

law L.and_self:
  for a: Bool
  {a == Bool.and(a, a) : Bool}

def L.and_self(a):
  match a:
    case True{}:
      {==}
    case False{}:
      {==}

# keeping s or not, as freshness sees it
law L.keep1:
  for b: Bool
  for +max: Nat
  for +ps: List<&2, String>
  for s: O.Snap
  for r: List<&2, O.Snap>
  {Bool.or(Bool.and(b, O.Bk.good(max, ps, s)), O.Bk.fresh(max, ps, r)) == O.Bk.fresh(max, ps, O.Bk.keep1(b, s, r)) : Bool}

def L.keep1(b, max, ps, s, r):
  match b:
    case True{}:
      {==}
    case False{}:
      {==}

def Laws.prune_fresh(max, ps, n, ss):
  match n ss:
    case 0n Con{+s, +rest}:
      %L.keep1(O.Bk.good(max, ps, s), max, ps, s, O.Bk.prune(max, ps, 0n, rest)) : {_ == Bool.or(O.Bk.good(max, ps, s), O.Bk.fresh(max, ps, rest)) : Bool}
      %L.and_self(O.Bk.good(max, ps, s)) : {Bool.or(_, O.Bk.fresh(max, ps, O.Bk.prune(max, ps, 0n, rest))) == Bool.or(O.Bk.good(max, ps, s), O.Bk.fresh(max, ps, rest)) : Bool}
      %Laws.prune_fresh(max, ps, 0n, rest) : {Bool.or(O.Bk.good(max, ps, s), O.Bk.fresh(max, ps, O.Bk.prune(max, ps, 0n, rest))) == Bool.or(O.Bk.good(max, ps, s), _) : Bool}
      {==}
    case 1n+k Con{+s, +rest}:
      %Laws.prune_fresh(max, ps, k, rest) : {Bool.or(O.Bk.good(max, ps, s), O.Bk.fresh(max, ps, O.Bk.prune(max, ps, k, rest))) == Bool.or(O.Bk.good(max, ps, s), _) : Bool}
      {==}
    case _ Nil{}:
      {==}

def Laws.partial_not_fresh():
  {==}

# The drill and the metrics
# -------------------------

def Laws.drill_same_passes():
  {==}

def Laws.drill_differs_fails():
  {==}

def Laws.drill_missing_fails():
  {==}

def Laws.drill_empty_live_fails():
  {==}

def Laws.metric_line():
  {==}

def Laws.metrics_read_back():
  {==}

def Laws.failed_mirror_keeps_last():
  {==}

def Laws.source_parts():
  {==}

def Laws.source_of_host():
  {==}

def Laws.restore_lands_in_parent():
  {==}

import Base

# The release pipeline's decisions, all of them: the lab's Nix and shell only
# fetch, build, copy and serve, and ask this file what to do. Its laws are in
# ../LAWS.bend, their proofs in ../PROOF.bend.
#
#   versions     "13.5.37" read as [13, 5, 37] and ordered part by part
#   manifests    NVIDIA's redistrib_X.Y.Z.json, as the lines manifest.sh writes
#   changes      what a new manifest changes, package by package
#   pins         the Nix file the packages are built from
#   gates        the checks a release passes before it is promoted
#   compat       whether a toolkit runs on a driver (NVIDIA's rules)
#   the channel  promote, hold or roll back

# Text ----------------------------------------------------------------------------

def keep.put(empty: Bool, h: String, r: List<&2, String>) -> List<&2, String>:
  match empty:
    case True{}:
      r
    case False{}:
      h <> r

# the non-empty lines
def nonempty(xs: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      Nil{}
    case +h <> t:
      keep.put(String.is_empty(String.trim(h)), String.trim(h), nonempty(t))

# Versions ------------------------------------------------------------------------

def ver.cons2(x: U32, r: Maybe<&2, List<&2, U32>>) -> Maybe<&2, List<&2, U32>>:
  match r:
    case Some{xs}:
      Some{x <> xs}
    case None{}:
      None{}

def ver.cons(m: Maybe<&2, U32>, r: Maybe<&2, List<&2, U32>>) -> Maybe<&2, List<&2, U32>>:
  match m:
    case Some{x}:
      ver.cons2(x, r)
    case None{}:
      None{}

# a part that is not a number (or is empty) makes the whole version None
def ver.part(+s: String) -> Maybe<&2, U32>:
  Bool.pick(Maybe<&2, U32>, String.is_empty(s), None{}, U32.read(s))

def ver.parts(ps: List<&2, String>) -> Maybe<&2, List<&2, U32>>:
  match ps:
    case Nil{}:
      Some{Nil{}}
    case h <> t:
      ver.cons(ver.part(h), ver.parts(t))

# "13.5.37" [13, 5, 37]; "13.x" None
def ver.read(s: String) -> Maybe<&2, List<&2, U32>>:
  ver.parts(String.split(String.trim(s), '.'))

def ver.valid(s: String) -> Bool:
  Maybe.is_some(&2, List<&2, U32>, ver.read(s))

def ver.of(s: String) -> List<&2, U32>:
  Maybe.default(&2, List<&2, U32>, ver.read(s), Nil{})

def ver.zeros(xs: List<&2, U32>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case x <> t:
      Bool.and(U32.is_zero(x), ver.zeros(t))

def ver.then(c: Cmp, r: Cmp) -> Cmp:
  match c:
    case EQ{}:
      r
    case o:
      o

# part by part; a missing part counts as 0 ("13.5" is "13.5.0")
def ver.cmp(a: List<&2, U32>, b: List<&2, U32>) -> Cmp:
  match a:
    case Nil{}:
      Bool.pick(Cmp, ver.zeros(b), EQ{}, LT{})
    case x <> xs:
      match b:
        case Nil{}:
          Bool.pick(Cmp, ver.zeros(x <> xs), EQ{}, GT{})
        case y <> ys:
          ver.then(U32.cmp(x, y), ver.cmp(xs, ys))

def ver.order(a: String, b: String) -> Cmp:
  ver.cmp(ver.of(a), ver.of(b))

def ver.lt(a: String, b: String) -> Bool:
  Cmp.is_lt(ver.order(a, b))

def ver.le(a: String, b: String) -> Bool:
  Cmp.is_le(ver.order(a, b))

def ver.major.of(ps: List<&2, String>) -> String:
  match ps:
    case m <> _:
      m
    case _:
      ""

# "13.5.37": "13"
def ver.major(s: String) -> String:
  ver.major.of(String.split(String.trim(s), '.'))

def ver.mm.of(ps: List<&2, String>) -> String:
  match ps:
    case m <> n <> _:
      m ++ "." ++ n
    case _:
      ""

# "13.5.37": "13.5"
def ver.mm(s: String) -> String:
  ver.mm.of(String.split(String.trim(s), '.'))

# Manifests -------------------------------------------------------------------------
#
# manifest.sh turns NVIDIA's JSON into lines, tab-separated:
#   release  13.5.0  2026-11-04
#   pkg      cuda_nvcc  13.5.37  cuda_nvcc/linux-x86_64/...tar.xz  <sha256>  <size>

type Entry is Data:
  Entry{name: String, version: String, path: String, sha: String, size: String}

type Manifest is Data:
  Manifest{release: String, date: String, entries: List<&2, Entry>}

def man.empty() -> Manifest:
  Manifest{"", "", Nil{}}

def man.set(r: String, d: String, m: Manifest) -> Manifest:
  match m:
    case Manifest{_, _, es}:
      Manifest{r, d, es}

def man.add(e: Entry, m: Manifest) -> Manifest:
  match m:
    case Manifest{r, d, es}:
      Manifest{r, d, e <> es}

def man.line(f: List<&2, String>, m: Manifest) -> Manifest:
  match f:
    case "release" <> r <> d <> _:
      man.set(r, d, m)
    case "pkg" <> n <> v <> p <> s <> z <> _:
      man.add(Entry{n, v, p, s, z}, m)
    case _:
      m

def man.parse.go(ls: List<&2, String>) -> Manifest:
  match ls:
    case Nil{}:
      man.empty()
    case h <> t:
      man.line(String.split(h, '\t'), man.parse.go(t))

def man.parse(s: String) -> Manifest:
  man.parse.go(String.lines(s))

def man.release(m: Manifest) -> String:
  match m:
    case Manifest{r, _, _}:
      r

def man.entries(m: Manifest) -> List<&2, Entry>:
  match m:
    case Manifest{_, _, es}:
      es

def entry.name(e: Entry) -> String:
  match e:
    case Entry{n, _, _, _, _}:
      n

def entry.is(+n: String, e: Entry) -> Bool:
  String.eq(entry.name(e), n)

def entry.find(+n: String, es: List<&2, Entry>) -> Maybe<&2, Entry>:
  match es:
    case Nil{}:
      None{}
    case +e <> t:
      Bool.pick(Maybe<&2, Entry>, entry.is(n, e), Some{e}, entry.find(n, t))

def entry.version(m: Maybe<&2, Entry>) -> String:
  match m:
    case Some{Entry{_, v, _, _, _}}:
      v
    case None{}:
      ""

# a package's version in a manifest ("" if it isn't there)
def man.version(+n: String, m: Manifest) -> String:
  entry.version(entry.find(n, man.entries(m)))

# Changes ----------------------------------------------------------------------------

type Change is Data:
  Added{name: String, to: String}
  Bumped{name: String, from: String, to: String}
  Kept{name: String, at: String}
  Back{name: String, from: String, to: String}
  Dropped{name: String, from: String}

def change.pick(n: String, o: String, v: String, c: Cmp) -> Change:
  match c:
    case LT{}:
      Bumped{n, o, v}
    case EQ{}:
      Kept{n, v}
    case GT{}:
      Back{n, o, v}

def change.of(+n: String, +v: String, m: Maybe<&2, Entry>) -> Change:
  match m:
    case None{}:
      Added{n, v}
    case Some{Entry{_, +o, _, _, _}}:
      change.pick(n, o, v, ver.order(o, v))

def changes.new(+olds: List<&2, Entry>, news: List<&2, Entry>) -> List<&2, Change>:
  match news:
    case Nil{}:
      Nil{}
    case Entry{+n, +v, _, _, _} <> t:
      change.of(n, v, entry.find(n, olds)) <> changes.new(olds, t)

def dropped.put(n: String, o: String, gone: Bool, r: List<&2, Change>) -> List<&2, Change>:
  match gone:
    case True{}:
      Dropped{n, o} <> r
    case False{}:
      r

def changes.gone(olds: List<&2, Entry>, +news: List<&2, Entry>) -> List<&2, Change>:
  match olds:
    case Nil{}:
      Nil{}
    case Entry{+n, o, _, _, _} <> t:
      dropped.put(n, o, Maybe.is_none(&2, Entry, entry.find(n, news)), changes.gone(t, news))

# every package of the new manifest, then every package it no longer has
def changes(old: Manifest, new: Manifest) -> List<&2, Change>:
  +o = man.entries(old)
  +n = man.entries(new)
  List.append(&2, Change, changes.new(o, n), changes.gone(o, n))

def change.show(c: Change) -> String:
  match c:
    case Added{n, v}:
      "added   " ++ n ++ " " ++ v
    case Bumped{n, o, v}:
      "bumped  " ++ n ++ " " ++ o ++ " -> " ++ v
    case Kept{n, v}:
      "kept    " ++ n ++ " " ++ v
    case Back{n, o, v}:
      "BACK    " ++ n ++ " " ++ o ++ " -> " ++ v ++ " (older than the pinned one)"
    case Dropped{n, o}:
      "dropped " ++ n ++ " " ++ o

def change.is_back(c: Change) -> Bool:
  match c:
    case Back{_, _, _}:
      True{}
    case _:
      False{}

def change.moves(c: Change) -> Bool:
  match c:
    case Kept{_, _}:
      False{}
    case _:
      True{}

def changes.show(cs: List<&2, Change>) -> List<&2, String>:
  match cs:
    case Nil{}:
      Nil{}
    case c <> t:
      change.show(c) <> changes.show(t)

def changes.backs(cs: List<&2, Change>) -> List<&2, Bool>:
  match cs:
    case Nil{}:
      Nil{}
    case c <> t:
      change.is_back(c) <> changes.backs(t)

# Pins: the Nix file nix/toolkit.nix builds from -------------------------------------

def pin.line(e: Entry) -> String:
  match e:
    case Entry{n, v, p, s, z}:
      "    " ++ n ++ " = { version = \"" ++ v ++ "\"; path = \"" ++ p ++ "\"; sha256 = \"" ++ s ++ "\"; size = " ++ z ++ "; };"

def pins.lines(es: List<&2, Entry>) -> List<&2, String>:
  match es:
    case Nil{}:
      Nil{}
    case e <> t:
      pin.line(e) <> pins.lines(t)

def pins(m: Manifest) -> String:
  match m:
    case Manifest{+r, d, es}:
      String.join(List.append(&2, String, [
        "# Written by `crl pins` from NVIDIA's redistrib_" ++ r ++ ".json: do not edit.",
        "{",
        "  release = \"" ++ r ++ "\";",
        "  date = \"" ++ d ++ "\";",
        "  packages = {"
      ], List.append(&2, String, pins.lines(es), ["  };", "}", ""])), "\n")

# Gates --------------------------------------------------------------------------------

type Gate is Data:
  Ok{name: String}
  Bad{name: String, why: String}

def gate.show(g: Gate) -> String:
  match g:
    case Ok{n}:
      "pass  " ++ n
    case Bad{n, w}:
      "FAIL  " ++ n ++ ": " ++ w

# the reasons of the gates that failed
def gates.why(gs: List<&2, Gate>) -> List<&2, String>:
  match gs:
    case Nil{}:
      Nil{}
    case Ok{_} <> t:
      gates.why(t)
    case Bad{n, w} <> t:
      (n ++ ": " ++ w) <> gates.why(t)

# a gates file's line: "pass NAME" or "fail NAME WHY" (tab-separated)
def gate.line(f: List<&2, String>, r: List<&2, Gate>) -> List<&2, Gate>:
  match f:
    case "pass" <> n <> _:
      Ok{n} <> r
    case "fail" <> n <> w <> _:
      Bad{n, w} <> r
    case _:
      r

def gates.parse.go(ls: List<&2, String>) -> List<&2, Gate>:
  match ls:
    case Nil{}:
      Nil{}
    case h <> t:
      gate.line(String.split(h, '\t'), gates.parse.go(t))

def gates.parse(s: String) -> List<&2, Gate>:
  gates.parse.go(String.lines(s))

# A tarball against its manifest entry: sums are sha256sum's lines
# ("<sha256>  <path>"), the mirror's own files.
def sum.of(+p: String, ls: List<&2, String>) -> String:
  match ls:
    case Nil{}:
      ""
    case +l <> t:
      Bool.pick(String, Bool.or(String.ends_with(l, "  " ++ p), String.ends_with(l, "/" ++ p)),
        String.take(l, 64n), sum.of(p, t))

def verify.pick(+n: String, +want: String, +got: String) -> Gate:
  Bool.pick(Gate, String.is_empty(got), Bad{"sha256 " ++ n, "not on the mirror"},
    Bool.pick(Gate, String.eq(want, got), Ok{"sha256 " ++ n},
      Bad{"sha256 " ++ n, "the manifest says " ++ want ++ ", the file is " ++ got}))

def verify.entry(+ls: List<&2, String>, e: Entry) -> Gate:
  match e:
    case Entry{n, _, +p, s, _}:
      verify.pick(n, s, sum.of(p, ls))

def verify.go(+ls: List<&2, String>, es: List<&2, Entry>) -> List<&2, Gate>:
  match es:
    case Nil{}:
      Nil{}
    case e <> t:
      verify.entry(ls, e) <> verify.go(ls, t)

def verify(m: Manifest, sums: String) -> List<&2, Gate>:
  verify.go(String.lines(sums), man.entries(m))

# Reproducibility: the same derivation built on build1 and on build2
# (a builder with no hash built nothing: that fails too)
def repro(+n: String, +h1: String, +h2: String) -> Gate:
  Bool.pick(Gate, Bool.or(String.is_empty(h1), String.is_empty(h2)),
    Bad{"reproducible " ++ n, "no NAR hash from " ++ Bool.pick(String, String.is_empty(h1), "build1", "build2")},
    Bool.pick(Gate, String.eq(h1, h2), Ok{"reproducible " ++ n},
      Bad{"reproducible " ++ n, "build1 gave " ++ h1 ++ ", build2 gave " ++ h2}))

# Compatibility: a toolkit on a driver (NVIDIA's CUDA Compatibility guide) ---------
#
# Minor version compatibility: an application built with any CUDA 13.x runs
# on a driver of branch 580 or newer (12.x: 525.60.13 or newer), with a
# limited feature set: PTX newer than the driver can't be JIT-compiled, so
# the application must carry SASS for its GPU. A toolkit's own features need
# its own driver branch. The branches, from NVIDIA's manifests (nvidia_driver,
# cuda_compat) and release notes.

type Row is Data:
  Row{key: String, val: String}

def table.get(+k: String, rs: List<&2, Row>) -> String:
  match rs:
    case Nil{}:
      ""
    case Row{+a, b} <> t:
      Bool.pick(String, String.eq(a, k), b, table.get(k, t))

# the oldest driver a major version runs on, under minor version compatibility
def compat.min() -> List<&2, Row>:
  [Row{"12", "525.60.13"}, Row{"13", "580.65.06"}]

# the driver each minor version was released with: its features need it
def compat.own() -> List<&2, Row>:
  [ Row{"13.0", "580.65.06"}
  , Row{"13.1", "590.48.01"}
  , Row{"13.2", "595.71.05"}
  , Row{"13.3", "610.43.02"}
  , Row{"13.4", "615.71.10"}
  , Row{"13.5", "620.70.06"} ]

type Fit is Data:
  Full{}
  Minor{why: String}
  Refused{why: String}

def fit.show(f: Fit) -> String:
  match f:
    case Full{}:
      "full: every feature of the toolkit"
    case Minor{w}:
      "minor version compatibility only: " ++ w
    case Refused{w}:
      "REFUSED: " ++ w

def compat.own.fit(+mm: String, +d: String, +own: String) -> Fit:
  Bool.pick(Fit, String.is_empty(own), Minor{"no driver branch is known for CUDA " ++ mm},
    Bool.pick(Fit, ver.le(own, d), Full{},
      Minor{"driver " ++ d ++ " is older than " ++ own ++ ", CUDA " ++ mm ++ "'s own; ship SASS for the GPU (newer PTX can't be JIT-compiled)"}))

def compat.min.fit(+maj: String, +mm: String, +d: String, +min: String) -> Fit:
  Bool.pick(Fit, String.is_empty(min), Refused{"CUDA " ++ maj ++ ".x is not in the compatibility table"},
    Bool.pick(Fit, ver.lt(d, min),
      Refused{"driver " ++ d ++ " is older than " ++ min ++ ", the oldest that runs CUDA " ++ maj ++ ".x"},
      compat.own.fit(mm, d, table.get(mm, compat.own()))))

def compat(+toolkit: String, +driver: String) -> Fit:
  +maj = ver.major(toolkit)
  Bool.pick(Fit, ver.valid(driver),
    compat.min.fit(maj, ver.mm(toolkit), driver, table.get(maj, compat.min())),
    Refused{"\"" ++ driver ++ "\" is not a driver version"})

def fit.tag(f: Fit) -> String:
  match f:
    case Full{}:
      "full"
    case Minor{_}:
      "minor"
    case Refused{_}:
      "refused"

def fit.ok(f: Fit) -> Bool:
  match f:
    case Refused{_}:
      False{}
    case _:
      True{}

# The client: a path is taken only with a signature by a trusted key -------------------

def trusted(+k: String, ks: List<&2, String>) -> Bool:
  match ks:
    case Nil{}:
      False{}
    case +h <> t:
      Bool.or(String.eq(h, k), trusted(k, t))

# signer: the key name of a valid signature on the path, None if unsigned
def accept(signer: Maybe<&2, String>, ks: List<&2, String>) -> Bool:
  match signer:
    case None{}:
      False{}
    case Some{k}:
      trusted(k, ks)

# A public cache -------------------------------------------------------------------

# What the lab builds may go to a public cache (cache.hhefesto.dev) only if
# none of its closure is unfree: NVIDIA's toolkits and their tarballs stay
# in the lab's own cache. unfree: those paths; cs: the closure's paths.
# The closure's unfree paths:
def unfree.in(+unfree: List<&2, String>, cs: List<&2, String>) -> List<&2, String>:
  match cs:
    case Nil{}:
      Nil{}
    case +h <> t:
      keep.put(Bool.not(trusted(h, unfree)), h, unfree.in(unfree, t))

def publish.of(bad: List<&2, String>) -> Gate:
  match bad:
    case Nil{}:
      Ok{"public: nothing unfree in the closure"}
    case h <> _:
      Bad{"public", "unfree, stays in the lab: " ++ h}

def publish(+unfree: List<&2, String>, cs: List<&2, String>) -> Gate:
  publish.of(unfree.in(unfree, cs))

# The channel ----------------------------------------------------------------------------

type Move is Data:
  Promote{to: String}
  Hold{why: List<&2, String>}
  Rollback{to: String}

def move.show(m: Move) -> String:
  match m:
    case Promote{v}:
      "promote " ++ v
    case Hold{ws}:
      String.join("hold" <> ws, "\n  ")
    case Rollback{v}:
      "rollback " ++ v

def move.is_hold(m: Move) -> Bool:
  match m:
    case Hold{_}:
      True{}
    case _:
      False{}

# a release goes forward only: the channel never moves to an older or the
# same version except by a rollback
def newer.why(+cur: String, +new: String) -> List<&2, String>:
  keep.put(Bool.or(String.is_empty(cur), ver.lt(cur, new)),
    "channel: " ++ new ++ " is not newer than the channel's " ++ cur, Nil{})

def move.of(ws: List<&2, String>, new: String) -> Move:
  match ws:
    case Nil{}:
      Promote{new}
    case w <> t:
      Hold{w <> t}

# promote new over cur only when every gate passed and new is newer
def promote(gs: List<&2, Gate>, +cur: String, +new: String) -> Move:
  move.of(List.append(&2, String, gates.why(gs), newer.why(cur, new)), new)

# The lab's text: config, the redist index, the channel ----------------------------------

# a line's words
def words(s: String) -> List<&2, String>:
  nonempty(String.split(s, ' '))

def first.word(s: String) -> String:
  ver.major.of(words(s))

def rest.words(ws: List<&2, String>) -> String:
  match ws:
    case _ <> t:
      String.join(t, " ")
    case _:
      ""

# a config's lines are "KEY VALUE...": the first line with KEY, its value
def conf.get(+k: String, ls: List<&2, String>) -> String:
  match ls:
    case Nil{}:
      ""
    case +l <> t:
      Bool.pick(String, String.eq(first.word(l), k), rest.words(words(l)), conf.get(k, t))

# the value's n-th word (from 0)
def nth(n: Nat, ws: List<&2, String>) -> String:
  match n:
    case 0n:
      ver.major.of(ws)
    case 1n+m:
      match ws:
        case Nil{}:
          ""
        case _ <> t:
          nth(m, t)

def newest.go(ls: List<&2, String>, +best: String) -> String:
  match ls:
    case Nil{}:
      best
    case +l <> t:
      newest.go(t, Bool.pick(String, Bool.and(ver.valid(l), Bool.or(String.is_empty(best), ver.lt(best, l))), l, best))

# the newest release a redist index lists ("" if none)
def newest(ls: List<&2, String>) -> String:
  newest.go(nonempty(ls), "")

# the first line of a text with p in it, trimmed ("" if none)
def line.with(+p: String, ls: List<&2, String>) -> String:
  match ls:
    case Nil{}:
      ""
    case +l <> t:
      Bool.pick(String, String.contains(l, p), String.trim(l), line.with(p, t))

# a text's last non-empty line, trimmed ("" if none)
def last.line(s: String) -> String:
  ver.major.of(List.reverse(&2, String, nonempty(String.lines(s))))

# the channel's history: "VERSION PATH" lines, newest first
def hist.versions(ls: List<&2, String>) -> List<&2, String>:
  match ls:
    case Nil{}:
      Nil{}
    case l <> t:
      first.word(l) <> hist.versions(t)

# `nix path-info --sigs`'s line "PATH<space or tab>KEY:SIG ...": the first KEY
def spaced(cs: List<&2, Char>) -> List<&2, Char>:
  match cs:
    case Nil{}:
      Nil{}
    case +c <> t:
      Bool.pick(Char, Char.is_space(c), ' ', c) <> spaced(t)

def tokens(s: String) -> List<&2, String>:
  words(String.from_list(spaced(String.to_list(s))))

def signer(s: String) -> String:
  ver.major.of(String.split(nth(1n, tokens(s)), ':'))

def signed.by(+k: String) -> Maybe<&2, String>:
  Bool.pick(Maybe<&2, String>, String.is_empty(k), None{}, Some{k})

# a run's exit status as a gate: its last words when it failed
def gate.of(+n: String, +code: U32, +out: String) -> Gate:
  Bool.pick(Gate, U32.is_eq(code, 0), Ok{n},
    Bad{n, "exit " ++ U32.show(code) ++ ": " ++ String.trim(String.reverse(String.take(String.reverse(out), 400n)))})

# history: the channel's releases, newest first; back to the one before
def rollback(hs: List<&2, String>) -> Move:
  match hs:
    case _ <> p <> _:
      Rollback{p}
    case _:
      Hold{["rollback: the channel has no earlier release"]}

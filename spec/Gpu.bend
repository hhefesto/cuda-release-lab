# The GPU stage: what a rented box did, against what NVIDIA's rules
# (Release.bend, compat) say it must do with its driver.
#
# gpu/box.sh runs on the box and writes the report, one row a line, fields
# split by tabs:
#   box      nvidia-smi  driver   580.95.05
#   box      nvidia-smi  gpu      NVIDIA GeForce RTX 3060
#   box      release     list     13.4.3 13.5.0
#   13.5.0   probe-sass  result   ran | launch-refused | refused | wrong | no-gpu
#   13.5.0   bang-gemm   built    yes | no     (NVRTC compiled and loaded it)
#   13.5.0   bang-gemm   rc       0
#   13.5.0   bang-gemm   ok       yes | no     (the test's "bit for bit")
# (and more rows, kept for the record: steps, error names, seconds).
#
# The programs (nix/gpu.nix):
#   probe-sass   SASS for the GPU, no PTX
#   probe-ptx    PTX only: the driver must JIT-compile it
#   bang-gemm, bang-glascan   ana's GPU tests: NVRTC compiles to SASS on the box
#
# What each must do, by the fit of the toolkit on the driver:
#   full      everything runs
#   minor     SASS runs (NVRTC's too); PTX newer than the driver is refused
#   refused   nothing runs on the GPU

import Base
import ./Release.bend as R

def progs() -> List<&2, String>:
  ["probe-sass", "probe-ptx", "bang-gemm", "bang-glascan"]

# what PROG must do with a toolkit whose fit on the driver is TAG
def expect(+tag: String, +prog: String) -> String:
  Bool.pick(String, String.eq(tag, "refused"), "refused",
    Bool.pick(String, Bool.and(String.eq(tag, "minor"), String.eq(prog, "probe-ptx")), "launch-refused",
      "ran"))

# Reading the report ------------------------------------------------------------

def fields(+l: String) -> List<&2, String>:
  String.split(l, '\t')

def rows.go(ls: List<&2, String>) -> List<&2, List<&2, String>>:
  match ls:
    case Nil{}:
      Nil{}
    case +l <> t:
      fields(l) <> rows.go(t)

def rows(+s: String) -> List<&2, List<&2, String>>:
  rows.go(R.nonempty(String.lines(s)))

def row.is(+a: String, +b: String, +c: String, +r: List<&2, String>) -> Bool:
  Bool.and(String.eq(R.nth(0n, r), a), Bool.and(String.eq(R.nth(1n, r), b), String.eq(R.nth(2n, r), c)))

# the value of the first row A B C ("" when there is none)
def get(+a: String, +b: String, +c: String, rs: List<&2, List<&2, String>>) -> String:
  match rs:
    case Nil{}:
      ""
    case +r <> t:
      Bool.pick(String, row.is(a, b, c, r), R.nth(3n, r), get(a, b, c, t))

def probe.seen(+r: String) -> String:
  Bool.pick(String, String.is_empty(r), "not run", r)

# a Bend test ran on the GPU when NVRTC's program loaded and it passed bit
# for bit; it loaded and then failed: "wrong"
def bang.seen(+built: String, +rc: String, +ok: String) -> String:
  Bool.pick(String, String.is_empty(rc), "not run",
    Bool.pick(String, String.eq(built, "yes"),
      Bool.pick(String, Bool.and(String.eq(rc, "0"), String.eq(ok, "yes")), "ran", "wrong"),
      "refused"))

# what PROG of release REL did on the box
def seen(+rel: String, +prog: String, +rs: List<&2, List<&2, String>>) -> String:
  Bool.pick(String, String.starts_with(prog, "probe-"), probe.seen(get(rel, prog, "result", rs)),
    bang.seen(get(rel, prog, "built", rs), get(rel, prog, "rc", rs), get(rel, prog, "ok", rs)))

# The verdict -------------------------------------------------------------------

def one(+rel: String, +drv: String, +tag: String, +rs: List<&2, List<&2, String>>, +prog: String) -> R.Gate:
  +want : String = expect(tag, prog)
  +got : String = seen(rel, prog, rs)
  +name : String = "CUDA " ++ rel ++ " on driver " ++ drv ++ " (" ++ tag ++ "): " ++ prog ++ " " ++ got
  Bool.pick(R.Gate, String.eq(want, got), R.Ok{name}, R.Bad{name, "the rules say " ++ want})

def per.prog(+rel: String, +drv: String, +tag: String, +rs: List<&2, List<&2, String>>, ps: List<&2, String>) -> List<&2, R.Gate>:
  match ps:
    case Nil{}:
      Nil{}
    case +p <> t:
      one(rel, drv, tag, rs, p) <> per.prog(rel, drv, tag, rs, t)

def per.rel(+drv: String, +rs: List<&2, List<&2, String>>, rels: List<&2, String>) -> List<&2, R.Gate>:
  match rels:
    case Nil{}:
      Nil{}
    case +r <> t:
      List.append(&2, R.Gate, per.prog(r, drv, R.fit.tag(R.compat(r, drv)), rs, progs()), per.rel(drv, rs, t))

def driver(+rs: List<&2, List<&2, String>>) -> String:
  get("box", "nvidia-smi", "driver", rs)

def gpu.name(+rs: List<&2, List<&2, String>>) -> String:
  get("box", "nvidia-smi", "gpu", rs)

def releases(+rs: List<&2, List<&2, String>>) -> List<&2, String>:
  R.words(get("box", "release", "list", rs))

# every program of every release, a gate each; a report without a driver
# or releases is a failed gate, never an empty pass
def verdict(+rs: List<&2, List<&2, String>>) -> List<&2, R.Gate>:
  +drv : String = driver(rs)
  +rels : List<&2, String> = releases(rs)
  Bool.pick(List<&2, R.Gate>, Bool.or(String.is_empty(drv), List.is_empty(&2, String, rels)),
    [R.Bad{"report", "no driver version or no releases in it"}],
    per.rel(drv, rs, rels))

# the rules' word for each release on the box's driver
def fits(+drv: String, rels: List<&2, String>) -> List<&2, String>:
  match rels:
    case Nil{}:
      Nil{}
    case +r <> t:
      ("CUDA " ++ r ++ " on " ++ drv ++ ": " ++ R.fit.show(R.compat(r, drv))) <> fits(drv, t)

# Picking a box -----------------------------------------------------------------
#
# The offers, cheapest first, one a line: id, GPU, TFLOPS, driver, $/h (the
# search already keeps only GPUs faster than olimpo's). A box is wanted for
# what its driver makes of each release: "full minor" is a driver that runs
# 13.4 with every feature and 13.5 under minor version compatibility.

def tags(+drv: String, rels: List<&2, String>) -> List<&2, String>:
  match rels:
    case Nil{}:
      Nil{}
    case +r <> t:
      R.fit.tag(R.compat(r, drv)) <> tags(drv, t)

def strs.eq(xs: List<&2, String>, ys: List<&2, String>) -> Bool:
  match xs:
    case Nil{}:
      List.is_empty(&2, String, ys)
    case x <> xt:
      match ys:
        case Nil{}:
          False{}
        case y <> yt:
          Bool.and(String.eq(x, y), strs.eq(xt, yt))

# the first offer whose driver gives the releases the wanted tags ("" if none)
def pick(+rels: List<&2, String>, +want: List<&2, String>, os: List<&2, List<&2, String>>) -> String:
  match os:
    case Nil{}:
      ""
    case +o <> t:
      Bool.pick(String, strs.eq(tags(R.nth(3n, o), rels), want), String.join(o, "\t"), pick(rels, want, t))

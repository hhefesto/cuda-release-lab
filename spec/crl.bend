import Base
import ./Release.bend as R

# crl: the lab's one command. The VMs' shell shims call it and do what it
# says; every decision is in Release.bend.
#
#   crl changes OLD NEW         what manifest NEW changes over OLD
#   crl pins NEW                the Nix pins of manifest NEW
#   crl verify MANIFEST SUMS    the tarballs (sha256sum's lines) against the
#                               manifest; exit 1 if one is wrong or missing
#   crl compat TOOLKIT DRIVER   does the toolkit run on the driver; exit 1 no
#   crl repro NAME H1 H2        the same output from both builders; exit 1 no
#   crl promote GATES CUR NEW   move the channel from CUR to NEW?; exit 1 hold
#   crl rollback HISTORY        the channel's release before the current one
#
# A manifest is manifest.sh's lines; GATES is "pass NAME" / "fail NAME WHY"
# lines, tab-separated; HISTORY the channel's releases, newest first.

def file.text.fin(p: File & Result<&1, &1, U32 & String, String>) -> IO(String):
  match p:
    case (f, Done{t}):
      do IO<String>:
        File.close(f)
        return t
    case (f, Fail{_}):
      do IO<String>:
        File.close(f)
        return ""

def file.text.go(r: Result<&1, &1, U32 & String, File>) -> IO(String):
  match r:
    case Done{f}:
      do IO<String>:
        p : File & Result<&1, &1, U32 & String, String> <- File.read(f, 16777216)
        file.text.fin(p)
    case Fail{_}:
      IO.pure(String, "")

# a file's text ("" when it can't be read)
def file.text(path: String) -> IO(String):
  do IO<String>:
    r : Result<&1, &1, U32 & String, File> <- File.open(path, "r")
    file.text.go(r)

def print.all(ls: List<&2, String>) -> IO(Unit):
  match ls:
    case Nil{}:
      IO.pure(Unit, Unit{})
    case l <> t:
      do IO<Unit>:
        IO.print(l)
        print.all(t)

def exit.if(bad: Bool) -> IO(Unit):
  match bad:
    case True{}:
      IO.exit(1)
    case False{}:
      IO.pure(Unit, Unit{})

def gates.lines(gs: List<&2, R.Gate>) -> List<&2, String>:
  match gs:
    case Nil{}:
      Nil{}
    case g <> t:
      R.gate.show(g) <> gates.lines(t)

def cmd.changes(old: String, new: String) -> IO(Unit):
  do IO<Unit>:
    a : String <- file.text(old)
    b : String <- file.text(new)
    print.all(R.changes.show(R.changes(R.man.parse(a), R.man.parse(b))))

def cmd.pins(new: String) -> IO(Unit):
  do IO<Unit>:
    a : String <- file.text(new)
    IO.print(R.pins(R.man.parse(a)))

def cmd.verify(man: String, sums: String) -> IO(Unit):
  do IO<Unit>:
    a : String <- file.text(man)
    s : String <- file.text(sums)
    +gs : List<&2, R.Gate> = R.verify(R.man.parse(a), s)
    print.all(gates.lines(gs))
    exit.if(Bool.not(List.is_empty(&2, String, R.gates.why(gs))))

def cmd.compat(+toolkit: String, +driver: String) -> IO(Unit):
  do IO<Unit>:
    +f : R.Fit = R.compat(toolkit, driver)
    IO.print("CUDA " ++ toolkit ++ " on driver " ++ driver ++ ": " ++ R.fit.show(f))
    exit.if(Bool.not(R.fit.ok(f)))

def cmd.repro(n: String, h1: String, h2: String) -> IO(Unit):
  do IO<Unit>:
    +g : R.Gate = R.repro(n, h1, h2)
    IO.print(R.gate.show(g))
    exit.if(Bool.not(List.is_empty(&2, String, R.gates.why([g]))))

def cmd.promote(gates: String, cur: String, new: String) -> IO(Unit):
  do IO<Unit>:
    g : String <- file.text(gates)
    +m : R.Move = R.promote(R.gates.parse(g), String.trim(cur), String.trim(new))
    IO.print(R.move.show(m))
    exit.if(R.move.is_hold(m))

def cmd.rollback(hist: String) -> IO(Unit):
  do IO<Unit>:
    h : String <- file.text(hist)
    +m : R.Move = R.rollback(R.nonempty(String.lines(h)))
    IO.print(R.move.show(m))
    exit.if(R.move.is_hold(m))

def usage() -> IO(Unit):
  do IO<Unit>:
    IO.print("usage: crl changes OLD NEW | pins NEW | verify MANIFEST SUMS | compat TOOLKIT DRIVER | repro NAME H1 H2 | promote GATES CUR NEW | rollback HISTORY")
    IO.exit(2)

def args.main(argv: List<String>) -> IO(Unit):
  match argv:
    case _ <> "changes" <> a <> b <> Nil{}:
      cmd.changes(a, b)
    case _ <> "pins" <> a <> Nil{}:
      cmd.pins(a)
    case _ <> "verify" <> a <> b <> Nil{}:
      cmd.verify(a, b)
    case _ <> "compat" <> a <> b <> Nil{}:
      cmd.compat(a, b)
    case _ <> "repro" <> a <> b <> c <> Nil{}:
      cmd.repro(a, b, c)
    case _ <> "promote" <> a <> b <> c <> Nil{}:
      cmd.promote(a, b, c)
    case _ <> "rollback" <> a <> Nil{}:
      cmd.rollback(a)
    case _:
      usage()

def main() -> IO(Unit):
  do IO<Unit>:
    argv : List<String> <- IO.args()
    args.main(argv)

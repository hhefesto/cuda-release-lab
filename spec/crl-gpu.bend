# crl-gpu: the GPU stage's two decisions (spec/Gpu.bend), apart from crl so
# that the VMs' crl stays the program the lab's runs tested.
#
#   crl-gpu pick OFFERS RELS WANT   the cheapest offer whose driver gives the
#                                   releases RELS ("13.4.3 13.5.0") the fits
#                                   WANT ("full minor")
#   crl-gpu verdict REPORT          what a box did (gpu/box.sh), against the rules

import Base
import ./Release.bend as R
import ./Gpu.bend as G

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

def cmd.verdict(report: String) -> IO(Unit):
  do IO<Unit>:
    s : String <- file.text(report)
    +rs : List<&2, List<&2, String>> = G.rows(s)
    IO.print("box: " ++ G.gpu.name(rs) ++ ", driver " ++ G.driver(rs))
    print.all(G.fits(G.driver(rs), G.releases(rs)))
    +gs : List<&2, R.Gate> = G.verdict(rs)
    print.all(gates.lines(gs))
    exit.if(Bool.not(List.is_empty(&2, String, R.gates.why(gs))))

def cmd.pick(offers: String, +rels: String, +want: String) -> IO(Unit):
  do IO<Unit>:
    s : String <- file.text(offers)
    +o : String = G.pick(R.words(rels), R.words(want), G.rows(s))
    Bool.pick(IO(Unit), String.is_empty(o), IO.die(Unit, 1, "no offer runs " ++ rels ++ " as " ++ want), IO.print(o))

def usage() -> IO(Unit):
  do IO<Unit>:
    IO.print("usage: crl-gpu pick OFFERS RELS WANT | verdict REPORT")
    IO.exit(2)

def args.main(argv: List<String>) -> IO(Unit):
  match argv:
    case _ <> "verdict" <> a <> Nil{}:
      cmd.verdict(a)
    case _ <> "pick" <> a <> b <> c <> Nil{}:
      cmd.pick(a, b, c)
    case _:
      usage()

def main() -> IO(Unit):
  do IO<Unit>:
    argv : List<String> <- IO.args()
    args.main(argv)

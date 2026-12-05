import Base

# Writes Drills.bend: the lab's run, quoted for the deck, from the run's
# result directory (nix build .#checks.x86_64-linux.lab), the committed
# pins and the sample's output:
#
#   bend DrillsGen.bend RESULT PINS SAMPLE WHEN > Drills.bend
#
# RESULT: the run's out (summary.txt, drills/*.txt); PINS: pins/13.5.0.nix;
# SAMPLE: the sample's out (nvcc.txt, elf.txt, run.txt); WHEN: when and
# from which commit the run was made, as the deck cites it.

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

def file.text(path: String) -> IO(String):
  do IO<String>:
    r : Result<&1, &1, U32 & String, File> <- File.open(path, "r")
    file.text.go(r)

# a character as it goes inside a Bend string
def esc.char(+c: Char) -> String:
  match c:
    case '\\':
      "\\\\"
    case '"':
      "\\\""
    case '\n':
      "\\n"
    case '\t':
      "  "
    case _:
      String.from_list([c])

def esc.go(cs: List<&2, Char>) -> String:
  match cs:
    case Nil{}:
      ""
    case +c <> t:
      esc.char(c) ++ esc.go(t)

def esc(s: String) -> String:
  "\"" ++ esc.go(String.to_list(s)) ++ "\""

# the first a lines and the last b lines, with a line saying how many were cut
def cut.with(+ls: List<&2, String>, +a: Nat, +b: Nat, +n: Nat) -> String:
  Bool.pick(String, Nat.is_le(n, Nat.add(Nat.add(a, b), 1n)), String.join(ls, "\n"),
    String.join(List.append(&2, String, List.take(&2, String, ls, a),
      ("… " ++ Nat.show(Nat.sub(n, Nat.add(a, b))) ++ " lines cut …") <> List.drop(&2, String, ls, Nat.sub(n, b))), "\n"))

def cut(+a: Nat, +b: Nat, s: String) -> String:
  +ls = String.lines(String.trim(s))
  cut.with(ls, a, b, List.length(&2, String, ls))

def def.str(+name: String, +s: String) -> String:
  "def " ++ name ++ "() -> String:\n  " ++ esc(s) ++ "\n\n"

def second(fs: List<&2, String>) -> String:
  match fs:
    case _ <> b <> _:
      String.trim(b)
    case _:
      ""

def first(fs: List<&2, String>) -> String:
  match fs:
    case a <> _:
      String.trim(a)
    case _:
      ""

# summary.txt's "NAME: exit S, N s" (or "boot: 7 VMs in N s") as a row
# [NAME, what follows the exit status]
def row.of(+l: String) -> String:
  +rest = second(String.split(l, ':'))
  +t = Bool.pick(String, String.starts_with(rest, "exit"), second(String.split(rest, ',')), rest)
  "[" ++ esc(first(String.split(l, ':'))) ++ ", " ++ esc(t) ++ "]"

def rows.go(ls: List<&2, String>) -> List<&2, String>:
  match ls:
    case Nil{}:
      Nil{}
    case +l <> t:
      +r = rows.go(t)
      Bool.pick(List<&2, String>, String.is_empty(String.trim(l)), r, row.of(l) <> r)

def rows.of(ls: List<&2, String>) -> String:
  "    " ++ String.join(rows.go(ls), ",\n    ") ++ "\n"

def drills.count(ls: List<&2, String>) -> Nat:
  match ls:
    case Nil{}:
      0n
    case +l <> t:
      Nat.add(Bool.pick(Nat, String.starts_with(l, "d"), 1n, 0n), drills.count(t))

def gen(+res: String, +pins: String, +sample: String, +when: String) -> IO(Unit):
  do IO<Unit>:
    sm : String <- file.text(res ++ "/summary.txt")
    p : String <- file.text(pins)
    nv : String <- file.text(sample ++ "/nvcc.txt")
    el : String <- file.text(sample ++ "/elf.txt")
    rn : String <- file.text(sample ++ "/run.txt")
    rel : String <- file.text(res ++ "/drills/03-release-13.5.0.txt")
    c2 : String <- file.text(res ++ "/drills/04-client-13.5.0.txt")
    d1 : String <- file.text(res ++ "/drills/d1-wrong-hash.txt")
    d3 : String <- file.text(res ++ "/drills/d3-old-driver.txt")
    d4 : String <- file.text(res ++ "/drills/d4-not-reproducible.txt")
    d5 : String <- file.text(res ++ "/drills/d5-unsigned.txt")
    d6 : String <- file.text(res ++ "/drills/d6-rollback.txt")
    r6 : String <- file.text(res ++ "/drills/06-client-after-rollback.txt")
    b1 : String <- file.text(res ++ "/drills/b1-backup.txt")
    b2 : String <- file.text(res ++ "/drills/b2-backup-metrics.txt")
    d7 : String <- file.text(res ++ "/drills/d7-restore-refuses-live.txt")
    d8 : String <- file.text(res ++ "/drills/d8-forge-lost.txt")
    r1 : String <- file.text(res ++ "/drills/r1-restore-forge.txt")
    r2 : String <- file.text(res ++ "/drills/r2-forge-back.txt")
    m1 : String <- file.text(res ++ "/drills/m1-alerts-quiet.txt")
    d9 : String <- file.text(res ++ "/drills/d9-cache-down.txt")
    r3 : String <- file.text(res ++ "/drills/r3-cache-back.txt")
    m2 : String <- file.text(res ++ "/drills/m2-grafana.txt")
    m3 : String <- file.text(res ++ "/drills/m3-metrics.txt")
    +ls : List<&2, String> = String.lines(sm)
    +n : Nat = drills.count(ls)
    IO.print(String.join([
      "# The lab's run, quoted for the deck. Written by deck/DrillsGen.bend from",
      "# the run's result/: do not edit.",
      "",
      "import Base",
      "",
      ""], "\n")
      ++ def.str("when", when)
      ++ def.str("cards.drills", Nat.show(n) ++ " / " ++ Nat.show(n))
      ++ def.str("pins", cut(9n, 2n, p))
      ++ def.str("sample", "$ nvcc --version\n" ++ cut(0n, 2n, nv) ++ "\n$ nvcc -arch=sm_90 -o hello sample/hello.cu && cuobjdump --list-elf hello\n" ++ String.trim(el) ++ "\n$ ./hello\n" ++ String.trim(rn))
      ++ def.str("release", cut(48n, 4n, rel))
      ++ def.str("client", cut(16n, 4n, c2))
      ++ def.str("d1", cut(30n, 6n, d1))
      ++ def.str("d3", cut(12n, 4n, d3))
      ++ def.str("d4", cut(12n, 4n, d4))
      ++ def.str("d5", cut(8n, 4n, d5))
      ++ def.str("d6", cut(12n, 4n, d6) ++ "\n\n" ++ cut(4n, 4n, r6))
      ++ def.str("backup", cut(24n, 4n, b1))
      ++ def.str("backup.metrics", cut(8n, 2n, b2))
      ++ def.str("d7", cut(8n, 2n, d7))
      ++ def.str("d8", cut(6n, 2n, d8) ++ "\n\n" ++ cut(16n, 4n, r1) ++ "\n\n" ++ cut(10n, 4n, r2))
      ++ def.str("d9", cut(4n, 2n, m1) ++ "\n\n" ++ cut(20n, 2n, d9) ++ "\n\n" ++ cut(20n, 2n, r3))
      ++ def.str("grafana", cut(14n, 2n, m2))
      ++ def.str("metrics", cut(40n, 4n, m3))
      ++ "def times() -> List<&2, List<&2, String>>:\n  [\n" ++ rows.of(ls) ++ "  ]\n")

def args.main(argv: List<String>) -> IO(Unit):
  match argv:
    case _ <> a <> b <> c <> d <> Nil{}:
      gen(a, b, c, d)
    case _:
      do IO<Unit>:
        IO.print("usage: bend DrillsGen.bend RESULT PINS SAMPLE WHEN > Drills.bend")
        IO.exit(2)

def main() -> IO(Unit):
  do IO<Unit>:
    argv : List<String> <- IO.args()
    args.main(argv)

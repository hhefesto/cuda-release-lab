import Base
import ./Release.bend as R
import ./Ops.bend as O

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

# publish UNFREE CLOSURE: may CLOSURE (store paths, one a line) go to a
# public cache, given the lab's UNFREE paths?
def cmd.publish(unfree: String, closure: String) -> IO(Unit):
  do IO<Unit>:
    u : String <- file.text(unfree)
    c : String <- file.text(closure)
    +g : R.Gate = R.publish(R.nonempty(String.lines(u)), R.nonempty(String.lines(c)))
    IO.print(R.gate.show(g))
    exit.if(Bool.not(List.is_empty(&2, String, R.gates.why([g]))))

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

# The lab's cycles: what the VMs run ------------------------------------------------
#
#   crl cycle CONF             (ci) a new release on redist through every gate
#   crl build CONF NAME REL ATTR  (ci) nix/build.nix's ATTR for release REL (or
#                              -) on both builders; their NAR hashes compared
#   crl back CONF              (ci) the channel back to the release before
#   crl client CONF [DRIVER]   (client) the channel's toolkit: compat, fetch, compile
#
# CONF: "KEY VALUE..." lines (nix/lab.nix writes them)

type Ran is Data:
  Ran{code: U32, out: String, err: String}

def got(r: Result<&1, &1, U32 & String, U32 & (String & String)>) -> Ran:
  match r:
    case Done{(code, (out, err))}:
      Ran{code, out, err}
    case Fail{(code, msg)}:
      Ran{127, "", msg}

def args.lin(xs: List<&2, String>) -> List<String>:
  match xs:
    case Nil{}:
      Nil{}
    case h <> t:
      h <> args.lin(t)

def run(prog: String, args: List<&2, String>, ms: U32) -> IO(Ran):
  do IO<Ran>:
    r : Result<&1, &1, U32 & String, U32 & (String & String)> <- Process.run(prog, args.lin(args), "", 268435456, ms)
    return got(r)

def ran.out(r: Ran) -> String:
  match r:
    case Ran{_, o, _}:
      o

def ran.ok(r: Ran) -> Bool:
  match r:
    case Ran{c, _, _}:
      U32.is_eq(c, 0)

def ran.gate(+n: String, r: Ran) -> R.Gate:
  match r:
    case Ran{c, o, e}:
      R.gate.of(n, c, o ++ e)

# ssh to a lab machine as root (the lab's key; nix/lab.nix)
def ssh(+host: String, cmd: List<&2, String>, ms: U32) -> IO(Ran):
  run("ssh", ("root@" ++ host) <> cmd, ms)

def file.put.fin(p: File & Result<&1, &1, U32 & String, Unit>) -> IO(Unit):
  match p:
    case (f, w):
      File.close(f)

def file.put.go(r: Result<&1, &1, U32 & String, File>, text: String) -> IO(Unit):
  match r:
    case Done{f}:
      do IO<Unit>:
        p : File & Result<&1, &1, U32 & String, Unit> <- File.write(f, text)
        file.put.fin(p)
    case Fail{_}:
      IO.pure(Unit, Unit{})

def file.put(path: String, text: String) -> IO(Unit):
  do IO<Unit>:
    r : Result<&1, &1, U32 & String, File> <- File.open(path, "w")
    file.put.go(r, text)

def say(s: String) -> IO(Unit):
  IO.print("crl: " ++ s)

# every entry's tarball from the mirror into dir
def fetch.all(+redist: String, +dir: String, es: List<&2, R.Entry>) -> IO(List<&2, R.Gate>):
  match es:
    case Nil{}:
      IO.pure(List<&2, R.Gate>, Nil{})
    case R.Entry{n, _, +p, _, _} <> t:
      do IO<List<&2, R.Gate>>:
        r : Ran <- run("curl", ["-sSf", "--create-dirs", "-o", dir ++ "/" ++ p, redist ++ "/" ++ p], 600000)
        +g : R.Gate = ran.gate("fetch " ++ n, r)
        rest : List<&2, R.Gate> <- fetch.all(redist, dir, t)
        return g <> rest

def paths(+dir: String, es: List<&2, R.Entry>) -> List<&2, String>:
  match es:
    case Nil{}:
      Nil{}
    case R.Entry{_, _, p, _, _} <> t:
      (dir ++ "/" ++ p) <> paths(dir, t)

def all.ok(gs: List<&2, R.Gate>) -> Bool:
  List.is_empty(&2, String, R.gates.why(gs))

# What a build left: its gates, and build1's output path
type Built is Data:
  Built{gates: List<&2, R.Gate>, out: String}

def built.gates(b: Built) -> List<&2, R.Gate>:
  match b:
    case Built{gs, _}:
      gs

def built.out(b: Built) -> String:
  match b:
    case Built{_, o}:
      o

# the output path a builder's `lab-build` printed: its last line
def out.of(r: Ran) -> String:
  R.last.line(ran.out(r))

# what Nix said it would build (or that there was nothing to build)
def built.says(r: Ran) -> String:
  match r:
    case Ran{_, _, +e}:
      +w = R.line.with("will be built", String.lines(e))
      Bool.pick(String, String.is_empty(w), "nothing to build (already in its store)", "nix: " ++ w ++ " ... " ++ R.last.line(R.line.with("-cuda-lab-toolkit-", String.lines(e))))

# REL's ATTR (nix/build.nix), evaluated and built on both builders at once,
# from the pins on forge: the gates are each build, and the same NAR hash
# from both
def build(+ls: List<&2, String>, +name: String, +rel: String, +attr: String) -> IO(Built):
  +b1 = R.nth(0n, R.words(R.conf.get("builders", ls)))
  +b2 = R.nth(1n, R.words(R.conf.get("builders", ls)))
  do IO<Built>:
    say("building " ++ name ++ " on " ++ b1 ++ " and " ++ b2 ++ " (each evaluates nix/build.nix with forge's pins)")
    c1 : Chan(Ran) <- IO.fork(Ran, ssh(b1, ["lab-build", rel, attr], 3600000))
    c2 : Chan(Ran) <- IO.fork(Ran, ssh(b2, ["lab-build", rel, attr], 3600000))
    r10 : Ran <- IO.join(Ran, c1)
    r20 : Ran <- IO.join(Ran, c2)
    +r1 : Ran = r10
    +r2 : Ran = r20
    h10 : Ran <- ssh(b1, ["nix-store", "--query", "--hash", out.of(r1)], 60000)
    +h1 : Ran = h10
    h20 : Ran <- ssh(b2, ["nix-store", "--query", "--hash", out.of(r2)], 60000)
    +h2 : Ran = h20
    say(b1 ++ ": " ++ built.says(r1))
    say(b2 ++ ": " ++ built.says(r2))
    say(name ++ ": " ++ out.of(r1))
    say("NAR hashes: " ++ String.trim(ran.out(h1)) ++ " (" ++ b1 ++ "), " ++ String.trim(ran.out(h2)) ++ " (" ++ b2 ++ ")")
    return Built{[ran.gate("build " ++ name ++ " on " ++ b1, r1), ran.gate("build " ++ name ++ " on " ++ b2, r2),
      R.repro(name, String.trim(ran.out(h1)), String.trim(ran.out(h2)))], out.of(r1)}

def cmd.build(conf: String, +name: String, +rel: String, +attr: String) -> IO(Unit):
  do IO<Unit>:
    c : String <- file.text(conf)
    b : Built <- build(String.lines(c), name, rel, attr)
    +gs : List<&2, R.Gate> = built.gates(b)
    print.all(gates.lines(gs))
    exit.if(Bool.not(all.ok(gs)))

# a promote is carried out: the cache takes OUT from build1 and moves the channel
def cycle.move(m: R.Move, +ls: List<&2, String>, +out: String, +nvcc: String) -> IO(Unit):
  match m:
    case R.Promote{+v}:
      +cache = R.conf.get("cache", ls)
      +b1 = R.nth(0n, R.words(R.conf.get("builders", ls)))
      do IO<Unit>:
        r0 : Ran <- ssh(cache, ["lab-channel", "set", v, out, nvcc, "http://" ++ b1 ++ ":5000"], 3600000)
        +r : Ran = r0
        IO.print(R.gate.show(ran.gate("channel " ++ v ++ " on " ++ cache, r)))
        exit.if(Bool.not(ran.ok(r)))
    case _:
      IO.exit(1)

# after the tarballs: pins to forge, builds, the sample, the driver, the move
def cycle.build(+ls: List<&2, String>, +new: String, +cur: String, +m: R.Manifest, +gs0: List<&2, R.Gate>) -> IO(Unit):
  +forge = R.conf.get("state", ls) ++ "/forge"
  +nvcc = R.man.version("cuda_nvcc", m)
  do IO<Unit>:
    file.put(forge ++ "/pins/" ++ new ++ ".nix", R.pins(m))
    a : Ran <- run("git", ["-C", forge, "add", "pins/" ++ new ++ ".nix"], 60000)
    k : Ran <- run("git", ["-C", forge, "commit", "-q", "-m", "CUDA " ++ new ++ ": pins from NVIDIA's redistrib_" ++ new ++ ".json"], 60000)
    p : Ran <- run("git", ["-C", forge, "push", "-q", "origin", "HEAD:master"], 60000)
    +gforge : R.Gate = ran.gate("pins pushed to forge", p)
    b0 : Built <- build(ls, "cuda-lab-toolkit-" ++ new, new, "toolkit")
    +b : Built = b0
    +out : String = built.out(b)
    +b1 : String = R.nth(0n, R.words(R.conf.get("builders", ls)))
    say("the sample on " ++ b1)
    s : Ran <- ssh(b1, ["lab-build", new, "sample"], 3600000)
    +gsample : R.Gate = ran.gate("nvcc compiles the sample (sm_90 SASS)", s)
    +driver : String = R.conf.get("driver", ls)
    +fit : R.Fit = R.compat(nvcc, driver)
    say("CUDA " ++ nvcc ++ " on the clients' driver " ++ driver ++ ": " ++ R.fit.show(fit))
    +gfit : R.Gate = Bool.pick(R.Gate, R.fit.ok(fit), R.Ok{"driver " ++ driver ++ ": " ++ R.fit.tag(fit)},
      R.Bad{"driver " ++ driver, R.fit.show(fit)})
    +gs : List<&2, R.Gate> = List.append(&2, R.Gate, gs0, gforge <> List.append(&2, R.Gate, built.gates(b), [gsample, gfit]))
    print.all(gates.lines(gs))
    +mv : R.Move = R.promote(gs, cur, new)
    IO.print(R.move.show(mv))
    cycle.move(mv, ls, out, nvcc)

# the gates the tarballs pass; then the rest only if they did
def cycle.after(+ls: List<&2, String>, +new: String, +cur: String, +m: R.Manifest, +gs: List<&2, R.Gate>, ok: Bool) -> IO(Unit):
  match ok:
    case True{}:
      cycle.build(ls, new, cur, m, gs)
    case False{}:
      do IO<Unit>:
        print.all(gates.lines(gs))
        say("the tarballs failed: nothing is built")
        IO.print(R.move.show(R.promote(gs, cur, new)))
        IO.exit(1)

def cycle.release(+ls: List<&2, String>, +new: String, +cur: String) -> IO(Unit):
  +redist = R.conf.get("redist", ls)
  +state = R.conf.get("state", ls)
  +json = state ++ "/redistrib_" ++ new ++ ".json"
  do IO<Unit>:
    say("CUDA " ++ new ++ " is on redist; the channel has " ++ Bool.pick(String, String.is_empty(cur), "nothing", cur))
    j : Ran <- run("curl", ["-sSf", "-o", json, redist ++ "/redistrib_" ++ new ++ ".json"], 120000)
    mr0 : Ran <- run("manifest.sh", json <> R.words(R.conf.get("pkgs", ls)), 60000)
    +mr : Ran = mr0
    +m : R.Manifest = R.man.parse(ran.out(mr))
    old : String <- file.text(state ++ "/m." ++ cur)
    file.put(state ++ "/m." ++ new, ran.out(mr))
    print.all(R.changes.show(R.changes(R.man.parse(old), m)))
    gf : List<&2, R.Gate> <- fetch.all(redist, state ++ "/dl", R.man.entries(m))
    sums : Ran <- run("sha256sum", paths(state ++ "/dl", R.man.entries(m)), 600000)
    +gs : List<&2, R.Gate> = List.append(&2, R.Gate, [ran.gate("manifest", j)], List.append(&2, R.Gate, gf, R.verify(m, ran.out(sums))))
    cycle.after(ls, new, cur, m, gs, all.ok(gs))

def cycle.pick(+ls: List<&2, String>, +new: String, +cur: String, fresh: Bool) -> IO(Unit):
  match fresh:
    case True{}:
      cycle.release(ls, new, cur)
    case False{}:
      say("nothing new on redist (newest " ++ new ++ ", channel " ++ cur ++ ")")

def cmd.cycle(conf: String) -> IO(Unit):
  do IO<Unit>:
    c : String <- file.text(conf)
    +ls : List<&2, String> = String.lines(c)
    +cache : String = R.conf.get("cache", ls)
    i : Ran <- run("curl", ["-sSf", R.conf.get("redist", ls) ++ "/index.txt"], 60000)
    h : Ran <- run("curl", ["-sSf", "http://" ++ cache ++ "/channel/current"], 60000)
    +new : String = R.newest(String.lines(ran.out(i)))
    +cur : String = R.first.word(ran.out(h))
    cycle.pick(ls, new, cur, Bool.and(Bool.not(String.is_empty(new)), Bool.or(String.is_empty(cur), R.ver.lt(cur, new))))

# the channel back one release
def back.do(+cache: String, m: R.Move) -> IO(Unit):
  match m:
    case R.Rollback{+v}:
      do IO<Unit>:
        r0 : Ran <- ssh(cache, ["lab-channel", "back", v], 600000)
        +r : Ran = r0
        IO.print(R.gate.show(ran.gate("channel back to " ++ v, r)))
        exit.if(Bool.not(ran.ok(r)))
    case _:
      IO.exit(1)

def back.go(+cache: String, +m: R.Move) -> IO(Unit):
  do IO<Unit>:
    IO.print(R.move.show(m))
    back.do(cache, m)

def cmd.back(conf: String) -> IO(Unit):
  do IO<Unit>:
    c : String <- file.text(conf)
    +ls : List<&2, String> = String.lines(c)
    +cache : String = R.conf.get("cache", ls)
    h : Ran <- run("curl", ["-sSf", "http://" ++ cache ++ "/channel/history"], 60000)
    back.go(cache, R.rollback(R.hist.versions(R.nonempty(String.lines(ran.out(h))))))

# the client: the channel's toolkit, if the driver runs it and its signature is trusted
def client.use(+ls: List<&2, String>, +path: String) -> IO(Unit):
  +cache = R.conf.get("cache", ls)
  +sample = R.conf.get("sample", ls)
  do IO<Unit>:
    say("fetching " ++ path ++ " from http://" ++ cache ++ ":5000 (signatures required)")
    f : Ran <- run("nix", ["copy", "--from", "http://" ++ cache ++ ":5000", path], 3600000)
    +gf : R.Gate = ran.gate("fetched, signed by a trusted key", f)
    IO.print(R.gate.show(gf))
    exit.if(Bool.not(all.ok([gf])))
    sg : Ran <- run("nix", ["path-info", "--sigs", path], 60000)
    +signer : String = R.signer(ran.out(sg))
    +acc : Bool = R.accept(R.signed.by(signer), R.words(R.conf.get("trusted", ls)))
    IO.print(R.gate.show(Bool.pick(R.Gate, acc, R.Ok{"signer " ++ signer ++ " is trusted"}, R.Bad{"signer", signer ++ " is not a trusted key"})))
    exit.if(Bool.not(acc))
    e : Ran <- run("nix-env", ["--profile", "/nix/var/nix/profiles/cuda", "--set", path], 60000)
    IO.print(R.gate.show(ran.gate("profile /nix/var/nix/profiles/cuda", e)))
    n0 : Ran <- run(path ++ "/bin/nvcc", ["-arch=sm_90", "-o", "/tmp/hello", sample], 1800000)
    +n : Ran = n0
    IO.print(R.gate.show(ran.gate("nvcc -arch=sm_90 hello.cu", n)))
    exit.if(Bool.not(ran.ok(n)))
    o : Ran <- run(path ++ "/bin/cuobjdump", ["--list-elf", "/tmp/hello"], 60000)
    IO.print(String.trim(ran.out(o)))
    x : Ran <- run("/tmp/hello", [], 60000)
    IO.print(String.trim(ran.out(x)))

def client.go(+ls: List<&2, String>, +driver: String, +cur: String) -> IO(Unit):
  +ws = R.words(cur)
  +v = R.nth(0n, ws)
  +nvcc = R.nth(2n, ws)
  +fit : R.Fit = R.compat(nvcc, driver)
  do IO<Unit>:
    say("the channel has CUDA " ++ v ++ " (nvcc " ++ nvcc ++ "); this driver is " ++ driver)
    IO.print(R.fit.show(fit))
    exit.if(Bool.not(R.fit.ok(fit)))
    client.use(ls, R.nth(1n, ws))

def cmd.client(conf: String, +driver: String) -> IO(Unit):
  do IO<Unit>:
    c : String <- file.text(conf)
    +ls : List<&2, String> = String.lines(c)
    h : Ran <- run("curl", ["-sSf", "http://" ++ R.conf.get("cache", ls) ++ "/channel/current"], 60000)
    client.go(ls, Bool.pick(String, String.is_empty(driver), R.conf.get("driver", ls), driver), String.trim(ran.out(h)))

# Backups (on `backup`) -------------------------------------------------------------
#
#   crl backup CONF        every source pulled, one restic snapshot of them
#                          all, the restore drill (the snapshot restored and
#                          every file compared with live), the copy to the
#                          mirror, and the metrics Prometheus reads
#   crl restore CONF HOST  HOST's source back from the newest snapshot, only
#                          where it is gone (a restore never overwrites live)
#
# CONF: repo, password, stage, drill, sources (HOST:DIR[:OWNER] ...), mirror
# (a restic repository), metrics (node_exporter's textfile)

def restic.on(+repo: String, +pw: String, args: List<&2, String>, ms: U32) -> IO(Ran):
  run("restic", List.append(&2, String, ["-r", repo, "--password-file", pw, "--no-cache"], args), ms)

# a repository, made if it is not one yet
def restic.init.if(+repo: String, +pw: String, there: Bool) -> IO(Ran):
  match there:
    case True{}:
      IO.pure(Ran, Ran{0, "", ""})
    case False{}:
      restic.on(repo, pw, ["init"], 600000)

def restic.ready(+repo: String, +pw: String) -> IO(Ran):
  do IO<Ran>:
    c : Ran <- restic.on(repo, pw, ["cat", "config"], 600000)
    restic.init.if(repo, pw, ran.ok(c))

# each source, copied whole into stage/HOST
def pull.all(+stage: String, ss: List<&2, String>) -> IO(List<&2, R.Gate>):
  match ss:
    case Nil{}:
      IO.pure(List<&2, R.Gate>, Nil{})
    case Con{+s, t}:
      +h = O.src.host(s)
      do IO<List<&2, R.Gate>>:
        x : Ran <- run("rm", ["-rf", stage ++ "/" ++ h], 600000)
        m : Ran <- run("mkdir", ["-p", stage ++ "/" ++ h], 60000)
        r : Ran <- run("scp", ["-rpq", "root@" ++ h ++ ":" ++ O.src.dir(s), stage ++ "/" ++ h ++ "/"], 1800000)
        +g : R.Gate = ran.gate("pull " ++ h ++ ":" ++ O.src.dir(s), r)
        rest : List<&2, R.Gate> <- pull.all(stage, t)
        return g <> rest

# each source restored from the snapshot, file by file against live
def drill.all(+got: String, ss: List<&2, String>) -> IO(List<&2, R.Gate>):
  match ss:
    case Nil{}:
      IO.pure(List<&2, R.Gate>, Nil{})
    case Con{+s, t}:
      +h = O.src.host(s)
      do IO<List<&2, R.Gate>>:
        l : Ran <- ssh(h, ["lab-fingerprint", O.src.dir(s)], 600000)
        r : Ran <- run("lab-fingerprint", [got ++ "/" ++ h ++ "/" ++ O.base.name(O.src.dir(s))], 600000)
        +g : R.Gate = O.drill(h, R.nonempty(String.lines(ran.out(l))), R.nonempty(String.lines(ran.out(r))))
        rest : List<&2, R.Gate> <- drill.all(got, t)
        return g <> rest

def backup.mirror(+ls: List<&2, String>) -> IO(List<&2, R.Gate>):
  +repo = R.conf.get("repo", ls)
  +pw = R.conf.get("password", ls)
  +mirror = R.conf.get("mirror", ls)
  do IO<List<&2, R.Gate>>:
    i : Ran <- restic.ready(mirror, pw)
    c : Ran <- restic.on(mirror, pw, ["copy", "--from-repo", repo, "--from-password-file", pw], 3600000)
    return [ran.gate("mirror " ++ mirror ++ " ready", i), ran.gate("copy to the mirror " ++ mirror, c)]

def cmd.backup(conf: String) -> IO(Unit):
  do IO<Unit>:
    c : String <- file.text(conf)
    +ls : List<&2, String> = String.lines(c)
    +repo : String = R.conf.get("repo", ls)
    +pw : String = R.conf.get("password", ls)
    +stage : String = R.conf.get("stage", ls)
    +dr : String = R.conf.get("drill", ls)
    +ss : List<&2, String> = R.words(R.conf.get("sources", ls))
    +out : String = R.conf.get("metrics", ls)
    say("backing up " ++ String.join(ss, " ") ++ " into " ++ repo)
    gp : List<&2, R.Gate> <- pull.all(stage, ss)
    i : Ran <- restic.ready(repo, pw)
    b0 : Ran <- restic.on(repo, pw, ["backup", "--host", "lab", "--tag", "lab", stage], 3600000)
    +b : Ran = b0
    say(R.line.with("snapshot", String.lines(ran.out(b))))
    +gb : List<&2, R.Gate> = List.append(&2, R.Gate, gp, [ran.gate("repository " ++ repo, i), ran.gate("restic backup", b)])
    x : Ran <- run("rm", ["-rf", dr], 600000)
    rr : Ran <- restic.on(repo, pw, ["restore", "latest", "--target", dr], 3600000)
    gd : List<&2, R.Gate> <- drill.all(dr ++ stage, ss)
    +gr : List<&2, R.Gate> = ran.gate("restic restore latest into " ++ dr, rr) <> gd
    gm0 : List<&2, R.Gate> <- backup.mirror(ls)
    +gm : List<&2, R.Gate> = gm0
    +gs : List<&2, R.Gate> = List.append(&2, R.Gate, gb, List.append(&2, R.Gate, gr, gm))
    print.all(gates.lines(gs))
    old0 : String <- file.text(out)
    +old : String = old0
    t : Ran <- run("date", ["+%s"], 60000)
    +now : String = String.trim(ran.out(t))
    file.put(out ++ ".new", O.metrics(now, all.ok(List.append(&2, R.Gate, gb, gr)), all.ok(gm), all.ok(gr),
      O.last.of("primary", String.lines(old)), O.last.of("mirror", String.lines(old))))
    v : Ran <- run("mv", [out ++ ".new", out], 60000)
    say("metrics in " ++ out)
    exit.if(Bool.not(all.ok(gs)))

# the restore: refused while HOST still has the source (it never overwrites
# live); else the newest snapshot's copy goes back, owned as it was, and is
# compared file by file with what the snapshot holds
def restore.go(+ls: List<&2, String>, +s: String, gone: Bool) -> IO(Unit):
  match gone:
    case False{}:
      do IO<Unit>:
        IO.print(R.gate.show(R.Bad{"restore " ++ s, "it is still there: a restore never overwrites live (move it away first)"}))
        IO.exit(1)
    case True{}:
      +repo = R.conf.get("repo", ls)
      +pw = R.conf.get("password", ls)
      +h = O.src.host(s)
      +d = O.src.dir(s)
      +got : String = "/var/lib/lab-backup/restore"
      +from = got ++ R.conf.get("stage", ls) ++ "/" ++ h ++ "/" ++ O.base.name(d)
      do IO<Unit>:
        x : Ran <- run("rm", ["-rf", got], 600000)
        r : Ran <- restic.on(repo, pw, ["restore", "latest", "--target", got, "--include", R.conf.get("stage", ls) ++ "/" ++ h], 3600000)
        m : Ran <- ssh(h, ["mkdir", "-p", O.dir.name(d)], 60000)
        c : Ran <- run("scp", ["-rpq", from, "root@" ++ h ++ ":" ++ O.dir.name(d) ++ "/"], 1800000)
        o : Ran <- ssh(h, ["chown", "-R", Bool.pick(String, String.is_empty(O.src.owner(s)), "root", O.src.owner(s)), d], 60000)
        l : Ran <- ssh(h, ["lab-fingerprint", d], 600000)
        f : Ran <- run("lab-fingerprint", [from], 600000)
        +gs : List<&2, R.Gate> = [ran.gate("restic restore latest (" ++ h ++ ")", r), ran.gate("copy back to " ++ h ++ ":" ++ d, c),
          ran.gate("owner", o), O.drill(h, R.nonempty(String.lines(ran.out(f))), R.nonempty(String.lines(ran.out(l))))]
        print.all(gates.lines(gs))
        exit.if(Bool.not(all.ok(gs)))

def cmd.restore(conf: String, +host: String) -> IO(Unit):
  do IO<Unit>:
    c : String <- file.text(conf)
    +ls : List<&2, String> = String.lines(c)
    +s : String = O.src.of(host, R.words(R.conf.get("sources", ls)))
    say("restoring " ++ s ++ " from the newest snapshot")
    e : Ran <- ssh(host, ["test", "!", "-e", O.src.dir(s)], 60000)
    restore.go(ls, s, Bool.and(ran.ok(e), Bool.not(String.is_empty(s))))

def usage() -> IO(Unit):
  do IO<Unit>:
    IO.print("usage: crl changes OLD NEW | pins NEW | verify MANIFEST SUMS | compat TOOLKIT DRIVER | repro NAME H1 H2 | publish UNFREE CLOSURE | promote GATES CUR NEW | rollback HISTORY")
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
    case _ <> "publish" <> a <> b <> Nil{}:
      cmd.publish(a, b)
    case _ <> "repro" <> a <> b <> c <> Nil{}:
      cmd.repro(a, b, c)
    case _ <> "promote" <> a <> b <> c <> Nil{}:
      cmd.promote(a, b, c)
    case _ <> "rollback" <> a <> Nil{}:
      cmd.rollback(a)
    case _ <> "cycle" <> a <> Nil{}:
      cmd.cycle(a)
    case _ <> "build" <> a <> b <> c <> d <> Nil{}:
      cmd.build(a, b, c, d)
    case _ <> "back" <> a <> Nil{}:
      cmd.back(a)
    case _ <> "client" <> a <> Nil{}:
      cmd.client(a, "")
    case _ <> "backup" <> a <> Nil{}:
      cmd.backup(a)
    case _ <> "restore" <> a <> b <> Nil{}:
      cmd.restore(a, b)
    case _ <> "client" <> a <> b <> Nil{}:
      cmd.client(a, b)
    case _:
      usage()

def main() -> IO(Unit):
  do IO<Unit>:
    argv : List<String> <- IO.args()
    args.main(argv)

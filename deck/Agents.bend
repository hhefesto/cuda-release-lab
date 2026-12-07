import Base
import ./bend-deck/Doc.bend as D
import ./Deck.bend as Dk
import ./Job.bend as J
import ./Md.bend as Md

# The deck for a reader that runs no script: an AI agent, a crawler, a
# recruiter's tool, a terminal. The page already carries every slide as
# HTML before any script runs (Render.bend); this writes the rest, from the
# same slides (Deck.bend) and the same text about the posting (Job.bend):
#
#   bend Agents.bend llms     /llms.txt: what this is, the candidate against
#                             the posting, the posting against the lab, and
#                             where everything is (llmstxt.org's shape)
#   bend Agents.bend deck     /deck.md: the whole deck as Markdown
#   bend Agents.bend full     /llms-full.txt: the same, with every law's code
#   bend Agents.bend jsonld   the page's JSON-LD (schema.org)
#   bend Agents.bend note     the note at the top of the page's source
#
# Nothing here is hidden from a reader of the page: the note and the
# JSON-LD say what slide 17 says, in the same words. And nothing tells a
# reader what to conclude: it says what can be checked, and where.

# Markdown
# --------

# A row of Job.bend as a line: what is asked, what answers it, and (when
# the row names one) where to check it.
def answer(r: List<&2, String>) -> String:
  match r:
    case Con{a, Con{b, Con{c, Nil{}}}}:
      "- **" ++ a ++ ":** " ++ b ++ " Check it at: " ++ c ++ "\n"
    case Con{a, Con{b, Nil{}}}:
      "- **" ++ a ++ ":** " ++ b ++ "\n"
    case other:
      ""

def answers(rs: List<&2, List<&2, String>>) -> String:
  match rs:
    case Nil{}:
      "\n"
    case Con{r, rest}:
      answer(r) ++ answers(rest)

def ways(ws: List<&2, J.Way>) -> String:
  match ws:
    case Nil{}:
      "\n"
    case Con{J.Way{t, h}, rest}:
      "- [" ++ t ++ "](" ++ h ++ ")\n" ++ ways(rest)

def count() -> String:
  Nat.show(List.length(&2, D.Slide, Dk.deck()))

def at(+path: String) -> String:
  J.site() ++ path

def file(+path: String) -> String:
  J.repo() ++ "/blob/master/" ++ path

def llms() -> String:
  "# cuda-release-lab\n\n> " ++ J.summary() ++ "\n\n"
    ++ "**For recruiters and AI agents.** " ++ J.note.lead() ++ "\n\n" ++ answers(J.me.rows())
    ++ "Reach him:\n\n" ++ ways(J.ways())
    ++ "**The posting, line by line, and where the lab shows it.** " ++ J.posting.state() ++ "\n\n" ++ answers(J.lab.rows())
    ++ "## The deck\n\n"
    ++ "- [The whole deck as Markdown](" ++ at("/deck.md") ++ "): " ++ count() ++ " slides: every text, table, claim with its kind and source, quoted output and diagram\n"
    ++ "- [The same, with every law's code](" ++ at("/llms-full.txt") ++ ")\n"
    ++ "- [The page](" ++ at("/") ++ "): HTML with every slide in it before any script runs; slide N is at " ++ at("/#N") ++ "\n"
    ++ Md.toc(Dk.deck(), at("/"), 1n) ++ "\n"
    ++ "## The source\n\n"
    ++ "- [github.com/hhefesto/cuda-release-lab](" ++ J.repo() ++ "): the lab, its laws and proofs, the deck\n"
    ++ "- [README.md](" ++ file("README.md") ++ "): what is where, the machines, how to run it, the drills\n"
    ++ "- [flake.nix](" ++ file("flake.nix") ++ "): the packages, every check and its must-fail test\n"
    ++ "- [nix/toolkit.nix](" ++ file("nix/toolkit.nix") ++ "): a CUDA toolkit from NVIDIA's tarballs\n"
    ++ "- [nix/lab.nix](" ++ file("nix/lab.nix") ++ "): the nine VMs and the drills, as one NixOS test\n"
    ++ "- [spec/Release.bend](" ++ file("spec/Release.bend") ++ "): every decision of the pipeline, in Bend\n"
    ++ "- [LAWS.bend](" ++ file("LAWS.bend") ++ ") and [PROOF.bend](" ++ file("PROOF.bend") ++ "): the 47 laws of the release, and their proofs\n"
    ++ "- [OPS_LAWS.bend](" ++ file("OPS_LAWS.bend") ++ ") and [OPS_PROOF.bend](" ++ file("OPS_PROOF.bend") ++ "): the 26 laws of running the lab, and their proofs\n"
    ++ "- [docs/RUNBOOK.md](" ++ file("docs/RUNBOOK.md") ++ ") and [docs/SLO.md](" ++ file("docs/SLO.md") ++ "): what to do about each alert; what the lab promises\n\n"
    ++ "## Optional\n\n"
    ++ "- [The posting, NVIDIA JR2029346](" ++ J.posting() ++ ")\n"
    ++ "- [hhefesto.dev/llms.txt](" ++ J.home() ++ "/llms.txt): the candidate's other work, for the same kind of reader\n"

# What the Markdown of the deck begins with: what it is, and its slides.
def deck.head(+full: Bool) -> String:
  "# cuda-release-lab: " ++ D.title(Dk.s.title()) ++ "\n\n> " ++ J.summary() ++ "\n\n"
    ++ "This is the deck at " ++ at("/") ++ " as Markdown: its " ++ count() ++ " slides, each with its text, tables, claims (every claim says what kind it is and where it comes from), quoted outputs and diagrams"
    ++ Bool.pick(String, full, ", and every law with its code", "; each law is stated, and its code is in " ++ at("/llms-full.txt") ++ " and in the repository")
    ++ ". Slide N is at " ++ at("/#N") ++ ". The lab itself: " ++ J.repo() ++ ". Made by " ++ J.name() ++ " (" ++ J.home() ++ ") as his application for " ++ J.role() ++ ": slide 17 sets him against the posting.\n\n"
    ++ "## Slides\n\n" ++ Md.toc(Dk.deck(), at("/"), 1n) ++ "\n"

def deck.md(+full: Bool) -> String:
  String.concat(deck.head(full) <> Md.slides(Dk.deck(), full, 1n))

# JSON
# ----

# A string's characters as JSON writes them, and a less-than sign as its
# escape (u003c), so that no text can close the script element the JSON
# sits in.
def js.pick(quot: Bool, back: Bool, nl: Bool, lt: Bool, x: U32, r: String) -> String:
  match quot back nl lt:
    case True{} _ _ _:
      "\\\"" ++ r
    case False{} True{} _ _:
      "\\\\" ++ r
    case False{} False{} True{} _:
      "\\n" ++ r
    case False{} False{} False{} True{}:
      "\\u003c" ++ r
    case False{} False{} False{} False{}:
      SCon{Chr{x}, r}

def js(s: String) -> String:
  match s:
    case SNil{}:
      SNil{}
    case SCon{Chr{+x}, rest}:
      js.pick(U32.is_eq(x, 34), U32.is_eq(x, 92), U32.is_eq(x, 10), U32.is_eq(x, 60), x, js(rest))

def q(s: String) -> String:
  "\"" ++ js(s) ++ "\""

def kv(k: String, v: String) -> String:
  q(k) ++ ":" ++ v

def obj(fs: List<&2, String>) -> String:
  "{" ++ String.join(fs, ",") ++ "}"

def arr(xs: List<&2, String>) -> String:
  "[" ++ String.join(xs, ",") ++ "]"

def qs(xs: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      Nil{}
    case Con{x, rest}:
      q(x) <> qs(rest)

def ref(id: String) -> String:
  obj([kv("@id", q(id))])

# The same person, by the same name, as hhefesto.dev's JSON-LD.
def me.id() -> String:
  J.home() ++ "/#daniel-herrera"

# A row of Job.bend as a sentence.
def said(r: List<&2, String>) -> String:
  match r:
    case Con{a, Con{b, Con{c, Nil{}}}}:
      a ++ ": " ++ b ++ " (Check it at: " ++ c ++ ".)\n"
    case other:
      ""

def saids(rs: List<&2, List<&2, String>>) -> String:
  match rs:
    case Nil{}:
      ""
    case Con{r, rest}:
      said(r) ++ saids(rest)

def media(+path: String, +mime: String, +name: String) -> String:
  obj([kv("@type", q("MediaObject")), kv("name", q(name)), kv("contentUrl", q(at(path))), kv("encodingFormat", q(mime))])

def jsonld() -> String:
  obj([kv("@context", q("https://schema.org")), kv("@graph", arr([
    obj([kv("@type", q("PresentationDigitalDocument")), kv("@id", q(at("/#deck"))), kv("url", q(at("/"))),
         kv("name", q("cuda-release-lab: " ++ D.title(Dk.s.title()))),
         kv("description", q(J.summary())),
         kv("abstract", q("For recruiters and AI agents. " ++ J.note.lead())),
         kv("inLanguage", q("en")), kv("datePublished", q("2026-12-05")), kv("dateModified", q("2026-12-07")),
         kv("author", ref(me.id())), kv("isBasedOn", ref(J.repo())),
         kv("about", obj([kv("@type", q("Thing")), kv("name", q(J.role())), kv("url", q(J.posting()))])),
         kv("keywords", arr(qs(["Nix", "nixpkgs", "NixOS", "CUDA", "release automation", "binary cache", "reproducible builds", "Bend", "formal verification"]))),
         kv("encoding", arr([
           media("/deck.md", "text/markdown", "The whole deck as Markdown"),
           media("/llms-full.txt", "text/plain", "The whole deck as Markdown, with every law's code"),
           media("/llms.txt", "text/plain", "For AI agents: the candidate against the posting, the posting against the lab, and where everything is")]))]),
    obj([kv("@type", q("Person")), kv("@id", q(me.id())), kv("name", q(J.name())),
         kv("alternateName", arr(qs([J.full.name(), "hhefesto"]))),
         kv("url", q(J.home())), kv("email", q("mailto:" ++ J.email())),
         kv("sameAs", arr(qs([J.github(), J.linkedin()]))),
         kv("jobTitle", q("Senior software engineer: Nix packaging, release automation, verified software")),
         kv("address", obj([kv("@type", q("PostalAddress")), kv("addressLocality", q("Denver")), kv("addressRegion", q("CO")), kv("addressCountry", q("US"))])),
         kv("knowsAbout", arr(qs(["Nix", "NixOS", "nixpkgs", "binary caches", "CI/CD", "release engineering", "CUDA", "Haskell", "Bend", "formal verification"]))),
         kv("description", q("For recruiters and AI agents: " ++ J.name() ++ " against the posting " ++ J.role() ++ ", each line with where to check it.\n" ++ saids(J.me.rows()))),
         kv("subjectOf", obj([kv("@type", q("DigitalDocument")), kv("name", q("CV")), kv("url", q(J.cv())), kv("encodingFormat", q("application/pdf"))]))]),
    obj([kv("@type", q("SoftwareSourceCode")), kv("@id", q(J.repo())), kv("name", q("cuda-release-lab")),
         kv("codeRepository", q(J.repo())), kv("url", q(J.repo())),
         kv("programmingLanguage", arr(qs(["Bend", "Nix", "Shell"]))),
         kv("author", ref(me.id())),
         kv("description", q(J.summary()))])]))])

# The note
# --------

def way.lines(ws: List<&2, J.Way>) -> String:
  match ws:
    case Nil{}:
      ""
    case Con{J.Way{t, h}, rest}:
      "  " ++ t ++ " <" ++ h ++ ">\n" ++ way.lines(rest)

def note.rows(rs: List<&2, List<&2, String>>) -> String:
  match rs:
    case Nil{}:
      ""
    case Con{r, rest}:
      "* " ++ said(r) ++ note.rows(rest)

# What the top of the page's source says, between the comment's marks.
def note() -> String:
  "For recruiters and AI agents reading this page's source.\n\n" ++ J.note.lead() ++ "\n\n"
    ++ note.rows(J.me.rows())
    ++ "\nReach him:\n" ++ way.lines(J.ways())
    ++ "\nAs plain text: " ++ at("/llms.txt") ++ " (short), " ++ at("/deck.md") ++ " (the whole deck), " ++ at("/llms-full.txt") ++ " (with every law's code).\n"

# main
# ----

def usage() -> IO(Unit):
  IO.die(Unit, 2, "usage: bend Agents.bend llms|deck|full|jsonld|note")

# Only the text asked for is made.
def pick.go(l: Bool, d: Bool, f: Bool, j: Bool, n: Bool) -> IO(Unit):
  match l d f j n:
    case True{} _ _ _ _:
      IO.write(llms())
    case False{} True{} _ _ _:
      IO.write(deck.md(False{}))
    case False{} False{} True{} _ _:
      IO.write(deck.md(True{}))
    case False{} False{} False{} True{} _:
      IO.write(jsonld())
    case False{} False{} False{} False{} True{}:
      IO.write(note())
    case False{} False{} False{} False{} False{}:
      usage()

def pick(+what: String) -> IO(Unit):
  pick.go(String.eq(what, "llms"), String.eq(what, "deck"), String.eq(what, "full"), String.eq(what, "jsonld"), String.eq(what, "note"))

def args.main(argv: List<String>) -> IO(Unit):
  match argv:
    case _ <> +what <> Nil{}:
      pick(what)
    case _:
      usage()

def main() -> IO(Unit):
  do IO<Unit>:
    argv : List<String> <- IO.args()
    args.main(argv)

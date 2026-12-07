import Base
import ./bend-deck/Doc.bend as D

# A deck as Markdown: what a reader gets who runs no script and wants no
# HTML (an AI agent, a terminal, a search index). Every slide's title and
# text, its tables, its claims with their kind and source, the outputs it
# quotes, its diagrams step by step, its laws and its links. The deck's
# text already writes code in backticks, as Markdown does, so a text goes
# in as it is.
#
# With `code`, each law is followed by its code; without, by nothing (the
# page and the repository have it).
#
# A graph (bars, shares, tiles, ratios, frames of an animation) is drawn,
# not written: Markdown has no words for it, and `whole` says whether a
# deck has none (deck/LAWS.bend: md_whole).

# A table's cell: a bar would end the cell, a line break the row.
def cell.ch(bar: Bool, nl: Bool, c: Char, r: String) -> String:
  match bar nl:
    case True{} _:
      SCon{'\\', SCon{'|', r}}
    case False{} True{}:
      SCon{' ', r}
    case False{} False{}:
      SCon{c, r}

def cell(s: String) -> String:
  match s:
    case SNil{}:
      SNil{}
    case SCon{+c, r}:
      cell.ch(Char.is_eq(c, '|'), Char.is_eq(c, '\n'), c, cell(r))

def row(xs: List<&2, String>) -> String:
  match xs:
    case Nil{}:
      "|\n"
    case Con{x, rest}:
      "| " ++ cell(x) ++ " " ++ row(rest)

def rule(xs: List<&2, String>) -> String:
  match xs:
    case Nil{}:
      "|\n"
    case Con{x, rest}:
      "| --- " ++ rule(rest)

def rows(rs: List<&2, List<&2, String>>) -> String:
  match rs:
    case Nil{}:
      ""
    case Con{r, rest}:
      row(r) ++ rows(rest)

def from(s: String) -> String:
  "Source: " ++ s ++ "\n\n"

def pre(s: String) -> String:
  "```\n" ++ s ++ "\n```\n\n"

def items(xs: List<&2, String>) -> String:
  match xs:
    case Nil{}:
      "\n"
    case Con{x, rest}:
      "- " ++ x ++ "\n" ++ items(rest)

def cards(cs: List<&2, D.Card>) -> String:
  match cs:
    case Nil{}:
      "\n"
    case Con{D.Card{b, w, k, s}, rest}:
      "- **" ++ b ++ "**: " ++ w ++ " (" ++ D.kind.name(k) ++ "; source: " ++ s ++ ")\n" ++ cards(rest)

def links(ls: List<&2, D.Link>) -> String:
  match ls:
    case Nil{}:
      "\n"
    case Con{D.Link{t, h}, rest}:
      "- [" ++ t ++ "](" ++ h ++ ")\n" ++ links(rest)

def projs(ps: List<&2, D.Proj>) -> String:
  match ps:
    case Nil{}:
      "\n"
    case Con{D.Proj{n, a, h, w}, rest}:
      "- [" ++ n ++ "](" ++ h ++ ") (" ++ a ++ "): " ++ w ++ "\n" ++ projs(rest)

def facts(fs: List<&2, D.Fact>) -> String:
  match fs:
    case Nil{}:
      "\n"
    case Con{D.Fact{k, s, r}, rest}:
      "- **" ++ D.kind.name(k) ++ ":** " ++ s ++ " (source: " ++ r ++ ")\n" ++ facts(rest)

# A diagram: its stops, then its steps in the order the page plays them.
def stop.name(m: Maybe<&2, D.Stop>) -> String:
  match m:
    case None{}:
      "?"
    case Some{D.Stop{c, r, n, s, z}}:
      n

def stops(ss: List<&2, D.Stop>) -> String:
  match ss:
    case Nil{}:
      "\n"
    case Con{D.Stop{c, r, n, s, z}, rest}:
      "- " ++ n ++ ": " ++ s ++ "\n" ++ stops(rest)

def fate(x: D.Fate) -> String:
  match x:
    case D.Lands{}:
      ""
    case D.Refused{}:
      " (refused)"

def hops(hs: List<&2, D.Hop>, +ss: List<&2, D.Stop>, +k: Nat) -> String:
  match hs:
    case Nil{}:
      "\n"
    case Con{D.Hop{f, t, w, s, x}, rest}:
      Nat.show(k) ++ ". " ++ stop.name(List.get(&2, D.Stop, ss, f)) ++ " to " ++ stop.name(List.get(&2, D.Stop, ss, t))
        ++ ", " ++ w ++ fate(x) ++ ": " ++ s ++ "\n" ++ hops(rest, ss, 1n+k)

def law.code(code: Bool, c: String) -> String:
  match code:
    case True{}:
      pre(c)
    case False{}:
      ""

def laws(ls: List<&2, D.Law>, +code: Bool) -> String:
  match ls:
    case Nil{}:
      ""
    case Con{D.Law{n, s, k, c}, rest}:
      "- `" ++ n ++ "`: " ++ s ++ " " ++ k ++ "\n\n" ++ law.code(code, c) ++ laws(rest, code)

def block(+code: Bool, b: D.Block) -> String:
  match b:
    case D.P{s}:
      s ++ "\n\n"
    case D.Ul{xs}:
      items(xs)
    case D.Claim{k, s, r}:
      "**" ++ D.kind.name(k) ++ ":** " ++ s ++ " (source: " ++ r ++ ")\n\n"
    case D.Tbl{+h, rs, s}:
      row(h) ++ rule(h) ++ rows(rs) ++ "\n" ++ from(s)
    case D.Pre{s}:
      pre(s)
    case D.Cards{cs}:
      cards(cs)
    case D.Note{s}:
      "> " ++ s ++ "\n\n"
    case D.Links{ls}:
      links(ls)
    case D.Anim{i, c, r, bs, +ss, hs, s}:
      "Diagram `" ++ i ++ "`: its stops, then its steps in order.\n\n" ++ stops(ss) ++ hops(hs, ss, 1n) ++ from(s)
    case D.Laws{h, ls, s}:
      "Each law: " ++ String.join(h, "; ") ++ ".\n\n" ++ laws(ls, code) ++ from(s)
    case D.Projs{ps, s}:
      projs(ps) ++ from(s)
    case D.Frame{h, t, s}:
      "[" ++ t ++ "](" ++ h ++ ")\n\n" ++ from(s)
    case D.Facts{fs}:
      facts(fs)
    case other:
      "(A graph, drawn on the page.)\n\n"

def blocks(bs: List<&2, D.Block>, +code: Bool) -> String:
  match bs:
    case Nil{}:
      ""
    case Con{b, rest}:
      block(code, b) ++ blocks(rest, code)

# Slide k (from 1), under its number and title.
def slide(+code: Bool, +k: Nat, s: D.Slide) -> String:
  match s:
    case D.Slide{kick, title, body}:
      "## " ++ Nat.show(k) ++ ". " ++ title ++ "\n\n" ++ kick ++ "\n\n" ++ blocks(body, code)

# The slides from the k-th on, a slide a piece (to join: String.concat).
def slides(ss: List<&2, D.Slide>, +code: Bool, +k: Nat) -> List<&2, String>:
  match ss:
    case Nil{}:
      Nil{}
    case Con{s, rest}:
      slide(code, k, s) <> slides(rest, code, 1n+k)

# The slides' titles, numbered, each a link to its place on the page at
# `base` (Nav.bend's addresses: "#1" is the first).
def toc(ss: List<&2, D.Slide>, +base: String, +k: Nat) -> String:
  match ss:
    case Nil{}:
      ""
    case Con{s, rest}:
      "- [" ++ Nat.show(k) ++ ". " ++ D.title(s) ++ "](" ++ base ++ "#" ++ Nat.show(k) ++ ")\n" ++ toc(rest, base, 1n+k)

# Whether Markdown writes a block whole: everything but a graph.
def block.whole(b: D.Block) -> Bool:
  match b:
    case D.P{s}:
      True{}
    case D.Ul{xs}:
      True{}
    case D.Claim{k, s, r}:
      True{}
    case D.Tbl{h, rs, s}:
      True{}
    case D.Pre{s}:
      True{}
    case D.Cards{cs}:
      True{}
    case D.Note{s}:
      True{}
    case D.Links{ls}:
      True{}
    case D.Anim{i, c, r, bs, ss, hs, s}:
      True{}
    case D.Laws{h, ls, s}:
      True{}
    case D.Projs{ps, s}:
      True{}
    case D.Frame{h, t, s}:
      True{}
    case D.Facts{fs}:
      True{}
    case other:
      False{}

def blocks.whole(bs: List<&2, D.Block>) -> Bool:
  match bs:
    case Nil{}:
      True{}
    case Con{b, rest}:
      block.whole(b) && blocks.whole(rest)

# Whether the Markdown of a deck leaves nothing of it out.
def whole(ss: List<&2, D.Slide>) -> Bool:
  match ss:
    case Nil{}:
      True{}
    case Con{D.Slide{k, t, body}, rest}:
      blocks.whole(body) && whole(rest)

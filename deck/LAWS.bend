# What depends on this deck's own slides. How a reader moves among them is
# bend-deck's (bend-deck/LAWS.bend: its laws hold for every deck, and its
# PROOF.bend proves them; the flake checks that too). PROOF.bend proves each
# law here; a law that turns out false is reported, not reworded.

import Base
import ./bend-deck/Nav.bend as N
import ./bend-deck/Doc.bend as D
import ./Deck.bend as Dk
import ./Md.bend as Md

# Every page's own address leads back to it (for as many pages as the deck has).
law addr_route:
  {N.addr_back(List.length(&2, D.Slide, Dk.deck())) == True{} : Bool}

# The deck
# --------

# Every claim on a slide names where it comes from, and every table, card
# and chart too (every bar under a chart heading that names its source).
law sourced:
  {D.sourced(Dk.deck()) == True{} : Bool}

# Every animation can be drawn: its bands and stops fit its grid, no two
# stops share a place, every hop joins two different stops that exist, no
# two hops join the same two, and no two animations share a name (a name is
# an animation's clock).
law drawn:
  {D.drawn(Dk.deck()) == True{} : Bool}

# For a reader that runs no script
# --------------------------------

# The deck as Markdown (/deck.md, /llms-full.txt; Md.bend) leaves nothing
# of a slide out: every block is one Markdown writes whole (none is a
# graph, which is drawn and not written).
law md_whole:
  {Md.whole(Dk.deck()) == True{} : Bool}

# The slides other texts name by number are the ones they mean: slide 2
# sets the posting against the lab, slide 17 against the candidate
# (Job.bend, Agents.bend, the page's source and /llms.txt say "slide 17").
law job_at_2:
  {Dk.kicker(2n) == "The job" : String}

law candidate_at_17:
  {Dk.kicker(17n) == "The candidate" : String}

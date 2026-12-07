# What depends on this deck's own slides. How a reader moves among them is
# bend-deck's (bend-deck/LAWS.bend: its laws hold for every deck, and its
# PROOF.bend proves them; the flake checks that too). PROOF.bend proves each
# law here; a law that turns out false is reported, not reworded.

import Base
import ./bend-deck/Nav.bend as N
import ./bend-deck/Doc.bend as D
import ./Deck.bend as Dk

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

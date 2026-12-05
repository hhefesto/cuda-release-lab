# The lab as built passes every rule of spec/Ops.bend: the list of failures
# of O.Check.all on its facts, computed by the checker and again by the
# BendTT kernel, is empty. When a rule fails, bend prints the list it
# computed (each failure names its rule and machine).
#
# Facts.bend is generated (nix/facts.nix); `nix build .#checks.x86_64-linux.ops`
# checks this file against the flake's facts.

import Base
import ./Ops.bend as O
import ./Facts.bend as F

def main() -> {O.Check.run(O.Check.all(), F.facts()) == [] : List<&2, String>}:
  {==}

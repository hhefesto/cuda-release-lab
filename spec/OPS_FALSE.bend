# A law that is false on purpose: the proofs check must refuse it. If
# `bend OPS_FALSE.bend --verdict` ever printed ALL PROOFS CHECK, the check
# could pass on anything, and flake.nix's spec-must-fail check fails.

import Base
import ./Release.bend as R
import ./Ops.bend as O

# "a restore that lost a file is as good as live"
law lost_file_restores:
  {O.drill("forge", ["9f2c  ./HEAD"], []) == O.drill("forge", ["9f2c  ./HEAD"], ["9f2c  ./HEAD"]) : R.Gate}

def lost_file_restores():
  {==}

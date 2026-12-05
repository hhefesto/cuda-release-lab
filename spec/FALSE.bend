# A release law that is false on purpose: the proofs check must refuse it.
# If `bend FALSE.bend --verdict` ever printed ALL PROOFS CHECK, checks.proofs
# could pass on anything, and flake.nix's release-must-fail check fails.

import Base
import ./Release.bend as R

# "CUDA 13.5 runs on an R575 driver under minor version compatibility"
# (it doesn't: R575 is a 12.x branch, LAWS.bend's r575_refuses_13)
law r575_runs_13_minor:
  {R.fit.tag(R.compat("13.5.37", "575.57.08")) == "minor" : String}

def r575_runs_13_minor():
  {==}

# The rules catch what they are for, and say so: on flake.nix's bad facts
# (forge no longer scraped and a "gpu" target that is no VM; the channel left
# out of the backup; the mirror moved onto forge, the VM it backs up; an alert
# with no runbook section) the failures are exactly these, in O.Check.all's
# order.

import Base
import ./Ops.bend as O
import ./Facts.bend as F

def main() -> {O.Check.run(O.Check.all(), F.facts()) == [
    "monitor: not scraped: forge",
    "monitor: scrapes no VM: gpu",
    "backups: state not backed up: cache",
    "backups: copy on a VM whose state it keeps: forge",
    "alerts: no runbook section for LabGpuHot"
  ] : List<&2, String>}:
  {==}

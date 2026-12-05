# cuda-release-lab: service levels

What the lab promises its users (the clients that take toolkits from the
channel), how each promise is measured, and what is alerted. The rules are
in `nix/ops.nix`; their thresholds in `infra/topology.nix` (`slo`); what to
do about each alert in docs/RUNBOOK.md. The design is directo's
(~/src/directo/docs/SLO.md), on VMs.

| service | SLI | SLO | window | alert |
|---|---|---|---|---|
| the channel (`http://cache/channel/current`) | blackbox probes returning 2xx | 99.5% | 30 d | `LabChannelFastBurn` (14.4x burn over 5 min and 1 h), `LabChannelDown` (30 s) |
| the binary cache (`cache:5000/nix-cache-info`) | probes returning 2xx | 99.5% | 30 d | `LabCacheDown` (30 s) |
| redist, forge | probes (HTTP, TCP) | best effort | | `LabRedistDown`, `LabForgeDown` |
| backups | the age of the last good backup, per copy; the drill's verdict | RPO <= 25 h; every snapshot restores to live, file for file | continuous | `LabBackupStale`, `LabMirrorStale`, `LabBackupMissing`, `LabBackupDrillFailed` |
| recovery | forge lost, restored from the backup and serving | RTO measured in the drill (`r1-restore-forge`) | each run | |

The burn-rate alert follows the SRE workbook: 14.4 times the budget's rate
consumes 2% of a 30-day budget in an hour, and both windows must agree so a
blip does not page and a recovered outage stops paging.

The probe alerts fire after 30 s (`slo.probeFor`), short so the drill
`d9-cache-down` can wait for one; a lab with real users would use minutes.

Measured in the lab's run (result/summary.txt): how long after the cache
stopped the alert fired, how long after it came back it resolved, and the
restore's RTO.

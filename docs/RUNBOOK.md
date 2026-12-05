# cuda-release-lab: the runbook

Every alert of `nix/ops.nix` has its section here, under its own name
(`## LabCacheDown`): spec/Ops.bend's `Runbook` rule checks it, and
`nix build .#checks.x86_64-linux.ops` fails while an alert has none.

Where things are, in the lab (`nix run .#lab`, then `start_all()`):

| what | where |
|---|---|
| Prometheus | `monitor:9090` (`lab-query 'PROMQL'` on monitor) |
| Alertmanager | `monitor:9093` (`lab-alerts` on monitor) |
| Grafana | `monitor:3000`, dashboard `cuda-release-lab` (uid `lab`), anonymous viewer |
| the backups | restic, `/var/lib/restic` on backup; the mirror `/var/lib/restic-mirror` on monitor |
| the pipeline | `crl cycle /etc/lab/ci.conf` on ci; the channel `http://cache/channel/` |

**Golden rule**: a restore never overwrites live (`crl restore` refuses
while the source is still there); move a damaged copy aside first and keep
it until the restore has been compared.

## LabCacheDown

The binary cache (harmonia on `cache:5000`) fails its probe. Clients cannot
fetch a toolkit; the channel may still answer.

1. On cache: `systemctl status harmonia.socket harmonia.service`;
   `journalctl -u harmonia -n 50`.
2. `systemctl start harmonia.socket`; the probe recovers in a scrape
   (5 s) and the alert resolves (the drill `d9-cache-back` measures it).
3. If the store is damaged: `nix-store --verify --check-contents` on
   cache; a path that fails is copied again from build1
   (`lab-channel set` re-copies with `nix copy`).

## LabChannelDown

`http://cache/channel/current` fails its probe: nginx on cache, or the
channel's files.

1. On cache: `systemctl status nginx`; `ls -l /var/www/channel`.
2. If the files are gone: `crl restore /etc/lab/backup.conf cache` on
   backup (the channel's history is in every snapshot).

## LabChannelFastBurn

The channel's probe has failed more than 7.2% of the last 5 minutes and of
the last hour: at that rate the 30-day budget of the 99.5% SLO
(docs/SLO.md) is gone in about two days. Treat as LabChannelDown; then no
release is promoted (`crl cycle`) until the cause is known.

## LabRedistDown

The redist mirror does not answer: no new release can be found, nothing
breaks for clients. On redist: `systemctl status nginx`;
`ls /var/www/redist`. Republish with `redist-publish VERSION`.

## LabForgeDown

The forge's git daemon does not answer on 9418: `crl cycle` cannot push
pins, the builders cannot clone them.

1. On forge: `systemctl status git-daemon`; `ls -ld /srv/git/lab.git`.
2. If the repository is gone or damaged: move it aside
   (`mv /srv/git/lab.git /srv/git/lab.git.bad`), then
   `crl restore /etc/lab/backup.conf forge` on backup. It restores the
   newest snapshot, gives it back to `git`, and compares every file with
   the snapshot (the drill `r1-restore-forge`).
3. Pins pushed after the snapshot are lost from forge but not from ci's
   clone: `git -C /var/lib/lab/forge push origin HEAD:master` on ci.

## LabVmDown

A VM's node_exporter has not answered for a minute: the VM is down, or
its network. `nix run .#lab`'s REPL: `vm.shell_interact()`; under TCG a VM
under load can stall, so look at `top` on olimpo before restarting it.

## LabDiskFull

A VM's disk is over 90% full. The builders and the cache fill up first:
`nix-collect-garbage` on a builder is safe (nothing there is a root);
on cache, the channel's paths are roots (`lab-channel set` copies them), so
collect only what no release in `/var/www/channel/history` holds.

## LabBackupStale

The primary's last good backup is older than 25 hours (a nightly backup
and an hour's slack).

1. On backup: `systemctl status lab-backup.service`;
   `journalctl -u lab-backup -n 80`. Each gate says what failed: a pull,
   the snapshot, the drill, or the mirror.
2. Run it by hand: `crl backup /etc/lab/backup.conf`.

## LabMirrorStale

The mirror (monitor's `/var/lib/restic-mirror`) is older than 25 hours: the
copy step failed (sftp to monitor, or the mirror's repository). The primary
is still good. `crl backup` copies every snapshot the mirror lacks, so the
next good run catches it up (spec: `copy_catches_up`).

## LabBackupMissing

No backup has reported for 25 hours since Prometheus started: the timer
never ran, or the metrics file is not written. `systemctl list-timers
lab-backup.timer` on backup; `ls -l /var/lib/node-text/backup.prom`.

## LabBackupDrillFailed

The last backup's restore did not give back every file of live: the
snapshot is not a backup. The gate names the first file that differs.
Do not prune anything; run `crl backup` again (a source written during the
pull differs honestly); if it differs again, `restic check --read-data` on
backup.

## Watchdog

Always firing, by design: it shows the path Prometheus -> Alertmanager
works. If it is missing from `lab-alerts`, alerting itself is broken: look
at Prometheus's `/api/v1/alertmanagers` and `systemctl status alertmanager`.

# cuda-release-lab

CUDA releases, from NVIDIA's redist manifests to a signed Nix binary cache,
on a network of nine local NixOS VMs, run the way a production service is
run: Prometheus, Alertmanager and Grafana watch it, restic backs it up and
restores it in a drill on every run. Every decision is a function in Bend
with laws, proven and rechecked by BendTT's Lean-verified kernel; Nix and
shell only fetch, build, copy and serve.

The deck: https://cuda-release-lab.hhefesto.dev (`deck/`, a bend-frp page).

By Daniel Herrera ([hhefesto.dev](https://hhefesto.dev)), as his application
for NVIDIA's JR2029346, "Senior Software Engineer, Nix Packaging and Release
Automation" (Kitmaker). Slide 2 of the deck sets the posting, line by line,
against the lab; slide 17 sets it against him, with where to check each
line.

For a reader that runs no script (an AI agent, a crawler, a terminal) the
deck is also text, written by Bend from the same slides:

| address | what |
|---|---|
| [`/llms.txt`](https://cuda-release-lab.hhefesto.dev/llms.txt) | in brief: what this is, the candidate against the posting, the posting against the lab, where everything is |
| [`/deck.md`](https://cuda-release-lab.hhefesto.dev/deck.md) | the whole deck as Markdown: every slide's text, tables, claims with kind and source, outputs, diagrams step by step |
| [`/llms-full.txt`](https://cuda-release-lab.hhefesto.dev/llms-full.txt) | the same, with every law's code |
| the page itself | every slide as HTML before any script runs; JSON-LD (schema.org) in its head; a note at the top of its source that says what slide 17 says |

## What is here

| path | what |
|---|---|
| `infra/topology.nix` | the one source of truth: releases, packages, the clients' driver, the VMs, what each keeps that must be backed up, the backup copies, the alerts' thresholds |
| `redist/redistrib_*.json` | NVIDIA's manifests (CUDA 13.4.3, 13.5.0), as nixpkgs keeps them |
| `tools/manifest.sh` | the manifest as lines `crl` reads (jq; linux-x86_64, the lab's packages) |
| `pins/*.nix` | what `crl pins` writes from each manifest (`checks.pins` keeps them in step) |
| `nix/toolkit.nix` | a toolkit from the pins: NVIDIA's tarballs by sha256, one tree, patched to the store |
| `nix/sample.nix`, `sample/hello.cu` | nvcc compiles a kernel to sm_90 SASS; cuobjdump; the binary starts |
| `spec/Release.bend` | the decisions: versions, manifests, changes, pins, gates, compatibility, signatures, the channel |
| `spec/Ops.bend` | running it: the rules the lab as built must pass, backups (freshness, the mirror's copy, retention), the restore drill, the metrics |
| `spec/crl.bend` | `crl`, the lab's one command (`cycle`, `build`, `back`, `client`, `backup`, `restore`, and the pure ones) |
| `LAWS.bend`, `PROOF.bend` | 47 laws of the release (three keep anything unfree out of a public cache) and their proofs (`bend PROOF.bend --verdict`) |
| `OPS_LAWS.bend`, `OPS_PROOF.bend` | 26 laws of running the lab and their proofs (directo's backup laws among them) |
| `spec/OpsCheck.bend`, `spec/OpsBad.bend`, `spec/FALSE.bend`, `spec/OPS_FALSE.bend` | the facts pass every rule; bad facts fail, naming exactly what is wrong; false laws are refused |
| `nix/lab.nix` | the VMs and the drills, as a NixOS test |
| `nix/cache.nix`, `nix/cache-test.nix` | the binary cache, pluggable: `s3` (Garage; the default), `files`, `harmonia`, all at `cache:5000`, signed by `lab-cache-1`; one three-VM test for each (`checks.cache-<backend>`) |
| `nix/ops.nix` | node_exporter everywhere; `monitor` (Prometheus, blackbox, Alertmanager, Grafana, the mirror); `backup` (restic, nightly) |
| `nix/facts.nix` | `spec/Facts.bend` read off the VMs as built: monitor's scrape targets and alert rules, backup's config, the runbook's sections |
| `docs/SLO.md`, `docs/RUNBOOK.md` | what the lab promises and how it is measured; what to do about each alert |
| `deck/` | the deck; `deck/Drills.bend` is the run's output, written by `bend deck/DrillsGen.bend RESULT pins/13.5.0.nix SAMPLE WHEN` |
| `deck/Job.bend` | the posting, line by line, and what answers each line: in the lab, and in its author's record (slides 2 and 17, and every text below, read it from here) |
| `deck/Md.bend`, `deck/Agents.bend` | the deck as Markdown, and what a reader with no script is given: `bend Agents.bend llms\|deck\|full\|jsonld\|note` |

## The machines

| VM | runs |
|---|---|
| redist | nginx in NVIDIA's layout; `redist-publish VERSION [PKG]` publishes a release (PKG tampered) |
| forge | git daemon: where `crl cycle` pushes the pins (state: backed up) |
| ci | `crl cycle`, `crl build`, `crl back` |
| build1, build2 | Nix builds over ssh; harmonia, unsigned |
| cache | the binary cache at `:5000`, signed with `lab-cache-1`: Garage (S3) behind nginx by default, or files, or harmonia (`infra/topology.nix`, `cache.backend`); the channel (`/channel/current`, `/channel/history`; state: backed up) |
| client | `crl client`: signed paths only; driver check; nvcc |
| monitor | Prometheus (`lab-query`), blackbox probes, Alertmanager (`lab-alerts`), Grafana (`:3000`, dashboard `cuda-release-lab`); the restic mirror |
| backup | restic: `crl backup` (02:15 nightly), `crl restore HOST` |
| every VM | node_exporter, with a textfile directory the lab's tools report through |

## Run it

```console
$ nix run .#gates                              # every gate and its must-fail test
$ nix run .#gates -- --lab                     # and the nine VMs with every drill
$ nix build .#checks.x86_64-linux.lab -L       # the VMs alone
$ ls result/drills/; cat result/summary.txt    # each step's and drill's output; times
$ nix run .#lab                                # the same VMs, by hand
$ nix build .#www                              # the deck: the page, llms.txt, deck.md, llms-full.txt
```

Without `/dev/kvm` QEMU emulates, and the lab is slow; it runs the same.
There is no CI service: the lab's rule is no remote server, so the gates run
on olimpo (`nix run .#gates`), and the lab's own pipeline runs on its `ci` VM.

## The cache: any backend, and a public one

Every backend of the lab's cache answers at `http://cache:5000` and signs
with `lab-cache-1`, so nothing else in the lab changes when it does.
`infra/topology.nix` picks one:

| backend | holds the NARs | holds the key | test |
|---|---|---|---|
| `s3` (default) | Garage (S3); nginx serves the bucket | nobody serving: signed once, at upload | `checks.cache-s3` |
| `files` | a directory of signed files; darkhttpd | nobody serving | `checks.cache-files` |
| `harmonia` | the cache VM's Nix store | the cache VM (signs as it serves) | `checks.cache-harmonia` |

S3 is the default: it is the shape of cache.nixos.org. Each test: the
cache takes a closure from a builder that signs nothing; a client trusting
another key refuses it; the client trusting `lab-cache-1` takes it; the
backend stops, `:5000` stops answering, it starts and answers again.

Outside the lab, `nix run .#cache-publish` (a person, on olimpo) signs what
the lab makes that is free (`crl`, its tools, the deck) with
`cuda-release-lab-1`, whose secret never leaves olimpo, and uploads what
cache.nixos.org lacks to `https://cache.hhefesto.dev/cuda-release-lab`, the
way directo's cache is fed. Each closure passes `crl publish` first
(`spec/Release.bend`; laws `unfree_closure_stays`, `free_closure_public`,
`empty_closure_public`): any toolkit or NVIDIA tarball in it, and it stays
in the lab. `--dry-run` signs locally and uploads nothing.

## Drills

| drill | what goes wrong | what stops it |
|---|---|---|
| d1 | 13.5.0 published with cuda_crt's tarball changed | `sha256 cuda_crt: the manifest says …, the file is …`; nothing built, the channel stays |
| d3 | a client with an R575 driver | `compat`: refused, CUDA 13.x needs 580.65.06 or newer |
| d4 | a derivation whose output differs per build | `reproducible lab-nondet: build1 gave …, build2 gave …` |
| d5 | a path from build2's unsigned cache | Nix: no signature by a trusted key |
| d6 | 13.5.0 found bad after release | `crl back`: the channel to 13.4.3; the client follows |
| d7 | a restore aimed at the channel, which is still there | `crl restore`: refused, a restore never overwrites live |
| d8 | forge's repository deleted | `crl restore forge`: back from the newest snapshot, owned by git, every file compared; the same history (r1, r2); the time is the run's `rto` |
| d9 | the cache's backend stopped (Garage) | the probe fails, `LabCacheDown` fires in Alertmanager; it comes back, it resolves (r3); the times are the run's `alert` row |

Every backup (`b1`) also restores its snapshot and compares every file with
live before it counts, and Prometheus alerts when a copy is older than 25 h
or the drill failed.

The builders evaluate `nix/build.nix` themselves, with the pins the watcher
pushed to forge, against the pinned nixpkgs; only nixpkgs and the build
tools are in their stores beforehand, so each fetches the tarballs from
redist and builds the toolkit.

Open: a missing-library drill; cuDNN and TensorRT; KVM; a backup copy off
olimpo (the no-remote rule leaves 3-2-1's off-site copy out).

# cuda-release-lab: the plan (2026-12-05)

For NVIDIA's Kitmaker team, JR2029346, "Senior Software Engineer, Nix
Packaging and Release Automation". It follows the Flox deck (~/src/directo,
devops-site/ and infra/): a deck plus the infra code it describes. This time
the infrastructure is **only a network of local VMs on olimpo**: nothing rented
and no remote server.

The owner, 2026-12-05: "I want to do something similar to what we did for Flox
(the deck + infra code). This time it should be with no rented or remote server
(all in a net of local VMs)."

## What the job asks, and the part of the lab that shows it

| the posting | the lab |
|---|---|
| Nix packages for CUDA Toolkit, cuDNN, TensorRT; dependencies, compatibility, reproducibility, usability | a package set built from NVIDIA's redist manifests (nixpkgs' `cudaPackages` 13.5 as the base: nvcc 13.5.37, cuDNN 9.27.0.42, TensorRT 11.4.0.106), with closure, RPATH and driver-compatibility checks |
| automation from finding a new release to generating, testing and delivering the package | `watch` finds the new manifest, a Bend generator writes the pins, CI builds and tests, `cache` serves only what passed |
| clear diagnostics, recovery from failures | the drills: each failure has a must-fail output, a message that names the cause, and a rollback |
| binary caches, artifact repositories | a signed cache; the client takes nothing unsigned |
| contributing back upstream | the generator's output is in nixpkgs' own format, so a fix can become a nixpkgs PR (none is opened without the owner's OK) |

## Topology (infra/topology.nix is the single source of truth)

All VMs are QEMU on olimpo, on one private network with no route out.

| VM | role |
|---|---|
| `redist` | a local mirror of NVIDIA's redist layout (`redistrib_X.Y.Z.json` and the tarballs), loaded from a pinned snapshot; the drill "NVIDIA publishes X.Y.Z+1" happens here |
| `watch` | the release watcher (Bend): polls `redist`, diffs the manifests, writes the pins, commits to `forge` |
| `forge` | a bare git server (the lab's upstream) |
| `ci` | evaluates the jobset and runs the gates; builds on the builders |
| `build1`, `build2` | remote builders; every package is built on both and the NAR hashes compared (reproducibility) |
| `cache` | the signed binary cache (harmonia); a channel pointer moves only on green, and moves back on rollback |
| `client` | a consumer: substitutes only from `cache`, checks signatures, compiles a sample with nvcc, checks driver compatibility against a declared driver version |

## The spec (Bend, proven with --verdict)

- versions: order, and a new release is newer than the pinned one
- compatibility: CUDA's driver/runtime rules (minor-version compatibility, the minimum driver per toolkit), as a table and its laws
- promotion: the channel moves only to a build that passed every gate; it never moves to an older version except by an explicit rollback
- cache: the client accepts a path only if signed by the lab's key
- reproducibility: a package is promoted only if both builders gave the same NAR hash

## Drills (each a must-fail, with its real output on a slide)

1. a wrong hash in a manifest
2. a library missing from the closure (broken RPATH)
3. a toolkit that needs a newer driver than the client's
4. an output that differs between build1 and build2
5. an unsigned path offered to the client
6. a bad release reaches the channel: rollback

## Deck

A bend-frp page like devops-site (Deck, Doc, Nav, Render, Claims, laws), with
animations for the release flow and the VM network, every law openable to its
code, and every claim tagged measured / tested / proved / open with its source.

## Phases

| phase | what | status |
|---|---|---|
| L0 | this plan; feasibility (nixpkgs pin has cudaPackages 13.5) | done |
| L1 | topology.nix, the VM network up, `redist` mirror with a small set (cudart, crt, nvcc, nvvm, cccl, cuobjdump) | done, under TCG (the owner, 12-05: "work with what you currently have") |
| L2 | Bend watcher + generator (`crl`), `forge`, `ci`, builders, `cache`, `client` | done |
| L3 | Bend spec and laws (`spec/Release.bend`, 44 laws, --verdict), the gates in `crl cycle` | done |
| L4 | drills, their outputs recorded (`nix build .#checks.x86_64-linux.lab`, result/drills/) | five of six; the missing-library drill open |
| L5 | deck (`deck/`, cuda-release-lab.hhefesto.dev) | done |
| L6 | monitoring, alerting, backups, the gates (below) | done |

Changed from the plan: `watch` is not its own VM (`crl cycle` on `ci` does
the watching); the builders evaluate `nix/build.nix` themselves with the
pins from forge (`lab-build`); reproducibility is NAR hashes compared across
build1 and build2.

## Blocker

olimpo's kernel: "SVM disabled (by BIOS) in MSR_VM_CR", so there is no
/dev/kvm. The VMs need SVM Mode turned on in the BIOS; without it QEMU falls
back to TCG, roughly 10-20x slower. The lab runs under TCG as it is (no
Nix setting can turn SVM on: the BIOS locks it until a power cycle).

## Rules

Bend for the logic, Nix (and zsh) only as thin shims. Nothing rented, no remote
server. No PR or delete without the owner's OK. The owner, 12-05: "you can
create a new github repo, commit, push and deploy" (github.com/hhefesto/
cuda-release-lab; the deck on xty, through enc).

## L6: running it like production (2026-12-05)

The owner, 12-05: "There are a lot of more lessons in ~/src/directo and the
new CI/CD tools (like prometheus and visualization, restic backups, et al).
Apply those into this project. You can commit, push and deploy".

| from directo | in the lab |
|---|---|
| enc's xty-observability.nix: Prometheus, node/blackbox exporters, burn-rate SLO alerts | `monitor` VM: every VM scraped, probes of the cache, the channel, redist and forge; 12 alerts (`nix/ops.nix`), docs/SLO.md |
| xty-dashboards.nix: Grafana, a dummy Alertmanager, a Watchdog | Grafana with the provisioned `cuda-release-lab` dashboard; Alertmanager with the null receiver; Watchdog |
| directo-backup: restic, a restore drill, a mirror, freshness metrics | `backup` VM: `crl backup` (pull, snapshot, drill, mirror copy, textfile metrics), `crl restore` (never over live) |
| the spec's Copies rule and backup laws, with proofs | spec/Ops.bend, OPS_LAWS.bend, OPS_PROOF.bend (directo's proofs carried over) |
| facts.nix: facts read off what the tools act on; Check.bend, BadNamed.bend | nix/facts.nix reads the VMs as built; ops, ops-must-fail, ops-bad-named |
| every gate has a must-fail test (FALSE.bend) | spec-must-fail, release-must-fail |
| docs/RUNBOOK.md | docs/RUNBOOK.md, one section per alert, checked by the Runbook rule |
| CI (GitHub Actions) | not taken: no remote server; `nix run .#gates` on olimpo |

Drills added: d7 (restore over live refused), d8 (forge lost, restored: RTO),
d9 (cache down: alert fires, resolves).

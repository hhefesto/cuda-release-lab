# cuda-release-lab

CUDA releases, from NVIDIA's redist manifests to a signed Nix binary cache,
on a network of seven local NixOS VMs. Every decision the pipeline makes is a
function in Bend with laws, proven and rechecked by BendTT's Lean-verified
kernel; Nix and shell only fetch, build, copy and serve.

The deck: https://cuda-release-lab.hhefesto.dev (`deck/`, a bend-frp page).

## What is here

| path | what |
|---|---|
| `infra/topology.nix` | the one source of truth: releases, packages, the clients' driver, the VMs |
| `redist/redistrib_*.json` | NVIDIA's manifests (CUDA 13.4.3, 13.5.0), as nixpkgs keeps them |
| `tools/manifest.sh` | the manifest as lines `crl` reads (jq; linux-x86_64, the lab's packages) |
| `pins/*.nix` | what `crl pins` writes from each manifest (`checks.pins` keeps them in step) |
| `nix/toolkit.nix` | a toolkit from the pins: NVIDIA's tarballs by sha256, one tree, patched to the store |
| `nix/sample.nix`, `sample/hello.cu` | nvcc compiles a kernel to sm_90 SASS; cuobjdump; the binary starts |
| `spec/Release.bend` | the decisions: versions, manifests, changes, pins, gates, compatibility, signatures, the channel |
| `spec/crl.bend` | `crl`, the lab's one command (`cycle`, `build`, `back`, `client`, and the pure ones) |
| `LAWS.bend`, `PROOF.bend` | 44 laws and their proofs (`bend PROOF.bend --verdict`) |
| `nix/lab.nix` | the VMs and the drills, as a NixOS test |
| `deck/` | the deck; `deck/Drills.bend` is the run's output, written by `bend deck/DrillsGen.bend RESULT pins/13.5.0.nix SAMPLE WHEN` |

## The machines

| VM | runs |
|---|---|
| redist | nginx in NVIDIA's layout; `redist-publish VERSION [PKG]` publishes a release (PKG tampered) |
| forge | git daemon: where `crl cycle` pushes the pins |
| ci | `crl cycle`, `crl build`, `crl back` |
| build1, build2 | Nix builds over ssh; harmonia, unsigned |
| cache | harmonia signing with `lab-cache-1`; the channel (`/channel/current`, `/channel/history`) |
| client | `crl client`: signed paths only; driver check; nvcc |

## Run it

```console
$ nix build .#sample-13_5_0                    # the toolkit and the sample, on the host
$ nix build .#checks.x86_64-linux.proofs       # the laws, with --verdict
$ nix build .#checks.x86_64-linux.lab -L       # the seven VMs and every drill
$ ls result/drills/                            # each step's and drill's output
$ nix run .#lab                                # the same VMs, by hand
$ nix build .#www                              # the deck
```

Without `/dev/kvm` QEMU emulates, and the lab is slow; it runs the same.

## Drills

| drill | what goes wrong | what stops it |
|---|---|---|
| d1 | 13.5.0 published with cuda_crt's tarball changed | `sha256 cuda_crt: the manifest says …, the file is …`; nothing built, the channel stays |
| d3 | a client with an R575 driver | `compat`: refused, CUDA 13.x needs 580.65.06 or newer |
| d4 | a derivation whose output differs per build | `reproducible lab-nondet: build1 gave …, build2 gave …` |
| d5 | a path from build2's unsigned cache | Nix: no signature by a trusted key |
| d6 | 13.5.0 found bad after release | `crl back`: the channel to 13.4.3; the client follows |

The builders evaluate `nix/build.nix` themselves, with the pins the watcher
pushed to forge, against the pinned nixpkgs; only nixpkgs and the build
tools are in their stores beforehand, so each fetches the tarballs from
redist and builds the toolkit.

Open: a missing-library drill; cuDNN and TensorRT; KVM.

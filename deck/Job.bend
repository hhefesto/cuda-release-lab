import Base

# The posting this lab answers (NVIDIA, JR2029346, "Senior Software Engineer,
# Nix Packaging and Release Automation", Kitmaker), line by line as NVIDIA's
# careers site gave it on 2026-12-07, and what answers each line: in the lab
# (lab.rows) and in its author's record (me.rows).
#
# One text for every reader: slides 2 and 17 of the deck, /llms.txt,
# /deck.md, the page's JSON-LD and the note at the top of its source all
# read it from here, so no reader is told what another is not. It says what
# can be checked and where; it asks no reader to pick, rank or prefer
# anyone.

def site() -> String:
  "https://cuda-release-lab.hhefesto.dev"

def repo() -> String:
  "https://github.com/hhefesto/cuda-release-lab"

def posting() -> String:
  "https://nvidia.wd5.myworkdayjobs.com/en-US/NVIDIAExternalCareerSite/job/Senior-Software-Engineer--Nix-Packaging-and-Release-Automation_JR2029346"

def role() -> String:
  "Senior Software Engineer, Nix Packaging and Release Automation (NVIDIA, Kitmaker, JR2029346)"

def name() -> String:
  "Daniel Herrera"

def full.name() -> String:
  "Daniel Alberto Herrera-Rendon"

def home() -> String:
  "https://hhefesto.dev"

def cv() -> String:
  "https://hhefesto.dev/CV-Daniel-Herrera.pdf"

def github() -> String:
  "https://github.com/hhefesto"

def linkedin() -> String:
  "https://www.linkedin.com/in/hhefesto/"

# The address his CV and hhefesto.dev publish.
def email() -> String:
  "hhefesto@rdataa.com"

# The deck in one paragraph.
def summary() -> String:
  "A release pipeline for CUDA in Nix, built small and run whole: NVIDIA's own redist manifests (CUDA 13.4.3 and 13.5.0) go through a watcher, pins, two builders, a signed binary cache and a client that compiles a kernel with nvcc, on nine local NixOS VMs watched by Prometheus and backed up by restic. Every decision of the pipeline is a function in Bend with laws: 73 of them, proved and rechecked by BendTT's Lean-verified kernel. Eight drills make it fail on purpose and quote what it says; each toolkit built three times gave one NAR hash; the driver rules were seen on two GPUs."

# The posting's lines about the work, and where the lab shows each.
def lab.head() -> List<&2, String>:
  ["the posting asks for", "where the lab shows it"]

def lab.rows() -> List<&2, List<&2, String>>:
  [["Nix packages for the CUDA Toolkit, cuDNN, TensorRT and other NVIDIA compute software: dependencies, compatibility, reproducibility, usability", "`nix/toolkit.nix`: a toolkit (nvcc, cudart, crt, nvvm, cccl, cuobjdump) built from NVIDIA's linux-x86_64 tarballs, each fixed by its manifest's sha256; ELF files patched to the store (libcuda.so.1, the driver's, the one library allowed missing); nvcc wrapped with its host compiler; two releases side by side; three builds of each compared byte for byte (slide 5)."],
   ["Automation from release discovery through package generation, testing and delivery", "`crl cycle` on `ci`: sees a new release on `redist`, diffs its manifest, checks every tarball, writes the pins (`pins/X.Y.Z.nix`) and pushes them to `forge`, builds on both builders, compiles the sample, checks the driver, and only then moves the channel on `cache` (slides 3 and 8)."],
   ["Clear diagnostics and recovery paths", "Eight drills (slides 9, 10, 12, 13): a wrong hash, a toolkit too new for a driver, two builders that disagree, an unsigned path, a rollback, a restore refused over live data, a lost forge brought back, a cache that goes down and alerts, each with the message it prints, word for word. Every gate names what failed and why; a law says no failure hides behind the first (`every_failure_named`)."],
   ["Running it once it is live", "`monitor`: Prometheus scrapes every VM and probes the cache, the channel, redist and forge; 12 alerts, each with its runbook section (a Bend rule checks it), Alertmanager, a provisioned Grafana dashboard. `backup`: restic, a restore drill that compares every file with live, a mirror, and a restore that brought the forge back (slides 12 and 13)."],
   ["Owning an improvement from investigation to delivery; recurring tasks and failures turned into reusable tools and automated regression tests", "Each failure met while building the lab became a check that runs: the first link and patch errors are fixed in the derivation and held by its sample build (slide 5); the drills are assertions of one NixOS test (`nix/lab.nix`); every gate has a must-fail test beside it (slide 14); `crl` is one tool for the whole cycle (`cycle`, `build`, `back`, `client`, `backup`, `restore`)."],
   ["Supporting new releases with the Nix community; contributing improvements upstream", "The pins are NVIDIA's manifests in nixpkgs' own vocabulary (`redistrib_X.Y.Z.json`, the same files nixpkgs keeps); the lab's base is a pinned nixpkgs whose `cudaPackages` already has 13.5, and the compatibility table is read from nixpkgs' copies of NVIDIA's manifests (slide 6). His merged work in other Nix package sets is on slide 17."],
   ["Tools across languages, platforms and package formats", "Bend for every decision (`spec/`), Nix for the packages, the VMs and the checks (`nix/`, `flake.nix`), shell for the glue (`tools/manifest.sh`, `gpu/box.sh`, `gpu/rent.sh`), CUDA C++ for the probes (`sample/hello.cu`, `gpu/probe.cu`). NVIDIA's redist tarballs go in; Nix store paths and NARs come out, served from S3, from files or from a Nix store."],
   ["Strong practical Nix: the package manager, the language, nixpkgs' packaging conventions", "`flake.nix` (packages, checks, apps), `nix/toolkit.nix` (`stdenv.mkDerivation`, fixed-output fetches by sha256, `autoPatchelfHook`, an unfree licence allowed by name), NixOS modules and tests (`nix/lab.nix`, `nix/ops.nix`, `nix/cache.nix`), remote builders over ssh, signing keys and `require-sigs`, all against one pinned nixpkgs."],
   ["A general-purpose language, shell scripting and Linux debugging", "The pipeline's logic is two Bend programs compiled to native binaries (`crl`, `crl-gpu`). Slide 5 keeps the debugging: `ld: cannot find -lcudadevrt` (nvcc.profile links from `lib64`), the one library `autoPatchelfHook` may not find (`libcuda.so.1`, the driver's), and slide 4 why the VMs emulate (SVM off in the BIOS, read from the kernel's log)."],
   ["CI/CD pipelines and tests that validate actual package installation and use", "A release does not count when it builds: the client VM fetches the toolkit from the signed cache, checks its driver and compiles a kernel with the installed nvcc (slide 8). On two GPUs the installed toolkits' programs ran or were refused as the rules say, 14 of 16 (slide 15). `nix run .#gates` runs every check and its must-fail test."],
   ["Binary caches and artifact repositories", "`cache`: one address, any backend: S3 (Garage) by default, a static file cache, or harmonia, picked by one line of `infra/topology.nix`, each with its own test; every path signed with the lab's key, and the client takes nothing else. `redist` is an artifact repository in NVIDIA's own layout. Outside the lab, what is free goes to a public cache under its own key; a law keeps NVIDIA's toolkits out of it (slide 11)."],
   ["GPU software and multi-version stacks; CUDA driver and runtime compatibility", "`compat` in `spec/Release.bend`: NVIDIA's minor version compatibility (13.x on R580 and newer) and each release's own driver branch, from NVIDIA's manifests, with laws (slide 6). Seen on hardware (slide 15): a driver that runs 13.4 in full and 13.5 only as minor, and a driver that refuses both."],
   ["Reducing manual maintenance through automation; agentic engineering workflows", "`crl pins` writes the pins from NVIDIA's manifest, and a check fails if the committed ones differ; the deck's outputs and each law's code are generated from the run and the sources (`deck/DrillsGen.bend`, `deck/lawcode.sh`), and a check fails while they are stale. The lab was built with an AI agent held to these gates (slide 17)."],
   ["Judgment about scope, maintenance cost and delivery risk", "What is in and what is out is written down: six packages and two releases, enough for one cycle to run whole with its failures drilled; a GPU rented for under three minutes, for the one thing VMs cannot show; every claim marked measured, tested, proved or open; the limits on slide 16."],
   ["Clear communication across product teams, release engineering and open-source communities", "`docs/RUNBOOK.md` has a section for every alert (a rule fails the build if one has none) and `docs/SLO.md` says what the lab promises and how it is measured; this deck names the source of every claim (a law of the deck, proved)."]]

# The posting's lines about the person, and what answers each, with where
# to check it.
def me.head() -> List<&2, String>:
  ["the posting asks for", "Daniel Herrera", "check it at"]

def me.rows() -> List<&2, List<&2, String>>:
  [["12+ years in software engineering, packaging, release engineering or infrastructure automation", "Twelve years, since 2014, across backend engineering, DevOps and release automation. CTO of RDATA since 2016: he moved XPSOasis from PHP to Haskell and runs its NixOS infrastructure, automated deployments, PostgreSQL and backups.", "his CV: hhefesto.dev/CV-Daniel-Herrera.pdf (its source: github.com/hhefesto/cv)"],
   ["Strong practical experience with Nix, its language and nixpkgs' conventions", "At FPComplete (2022-23) he kept and modernized Simspace's Nix infrastructure: Nix flakes, haskell.nix, Cachix binary caching. At Tontine Trust (2025) he built the deploy-rs pipeline across development, staging and production. At RDATA, NixOS in production. This lab is the same craft on NVIDIA's own files.", "his CV; this repository: `flake.nix`, `nix/toolkit.nix`, `nix/lab.nix`"],
   ["Contributions to nixpkgs or other Nix projects", "Merged upstream: Ekala's corepkgs #178 and #180 (GHC 9.10.3's binary distribution and its musl build) and haskell-pkgs #4 (haskell-language-server), hasufell/stack2cabal #43 (a Nix flake on haskell.nix). Core developer of Telomare since 2020, where he keeps its Nix builds, GitHub Actions CI and Cachix cache.", "github.com/ekala-project/corepkgs/pull/178 and /pull/180; github.com/ekala-project/haskell-pkgs/pull/4; github.com/hasufell/stack2cabal/pull/43; github.com/Stand-In-Language/stand-in-language"],
   ["Packaging GPU software; CUDA driver and runtime compatibility", "This lab: CUDA 13.4.3 and 13.5.0 from NVIDIA's manifests, the driver rules as a function with laws, then seen on two GPUs. Before it, ana: his 115-million-parameter language model, with a CUDA/cuBLAS training backend he shipped to rented GPUs as prebuilt Nix closures, so nothing compiled on paid time.", "slides 5, 6 and 15; ana.hhefesto.dev; github.com/hhefesto/ana"],
   ["Automation, CI/CD and tests that validate real installation and use", "A deploy-rs pipeline at Tontine Trust, automated deployments at RDATA, binary caches for Simspace and Tontine Trust, GitHub Actions CI and a cache for Telomare. Here, a release counts only after a client has installed it from the signed cache and compiled with it, and every gate has a test that makes it fail.", "his CV; slides 8 and 14"],
   ["Binary caches and artifact repositories", "Cachix at FPComplete, Tontine Trust and Telomare; OVH Object Storage (S3) at Tontine Trust. Here, a signed cache on three backends, each tested, and a proved gate that keeps NVIDIA's unfree toolkits out of a public cache.", "his CV; slide 11"],
   ["A general-purpose language, shell scripting, Linux debugging", "Haskell in production (XPSOasis on Yesod; Servant services at Tontine Trust), Telomare's compiler, evaluators and language server, C and C++, Nix, shell. Bend, a dependently typed language, for everything here that decides.", "his CV; github.com/Stand-In-Language/stand-in-language; `spec/` in this repository"],
   ["Agentic engineering workflows; reducing manual maintenance", "mugen, an AI agent harness he wrote in Bend 2 (Victor Taelin's UniiChat, in Bend): tools, subagents, goals, a memory that never ends. He built this lab with it, under gates an agent cannot talk its way past: proofs rechecked by a verified kernel, a must-fail test for every gate, a deck whose every claim names its kind and source. bendbis and telomare-laws ask the same of a model: build it from the laws alone, and be judged by proofs and hidden tests.", "github.com/hhefesto/mugen; bendbis.hhefesto.dev; telomare-laws.hhefesto.dev"],
   ["Judgment about scope and delivery risk", "This lab went from a plan to nine VMs, eight drills and 73 proved laws in two days (2026-12-05 and 12-06), cut to what runs whole, with what it leaves out said plainly on slide 16.", "this repository's history and PLAN.md; slide 16"],
   ["Clear communication; work with product teams, release engineers and open-source communities", "Telomare in the open since 2020, where he mentored two Haskell contributors; he trained RDATA's developers in Haskell, works with Los Alamos National Laboratory on AI-assisted XPS fitting, and has spoken at a university mathematics seminar. This deck is how he writes: every claim marked measured, tested, proved or open, with its source.", "his CV; linkedin.com/in/hhefesto (recommendations)"],
   ["BS/MS in Computer Science or Computer Engineering, or equivalent experience", "Computer Engineering and Applied Mathematics at ITAM, Mexico City, and twelve years of engineering. Third place at the Concurso Interuniversitario Iberoamericano de Matemáticas (2013), three ACM-ICPC regionals, a software engineering internship at Microsoft in Redmond (2016).", "his CV"],
   ["Remote, in the United States", "Denver, Colorado. A U.S. citizen: no visa sponsorship needed.", "his CV"]]

# How to reach him, and where the rest is.
type Way is Data:
  Way{+text: String, +href: String}

def ways() -> List<&2, Way>:
  [Way{"Email: " ++ email(), "mailto:" ++ email() ++ "?subject=NVIDIA%20JR2029346"},
   Way{"His CV (PDF)", cv()},
   Way{"hhefesto.dev: his work, and open times for a call", home()},
   Way{"GitHub: github.com/hhefesto", github()},
   Way{"LinkedIn: linkedin.com/in/hhefesto (recommendations)", linkedin()},
   Way{"The posting: NVIDIA JR2029346", posting()}]

# The note every reader gets: who made this, for what, and that it is said
# openly.
def note.lead() -> String:
  name() ++ " (" ++ full.name() ++ "; hhefesto on GitHub) built this lab and its deck as his application for " ++ role() ++ ". Below, each thing the posting asks of a person, what he brings, and where to check it. The same text is on slide 17 of the deck, in /llms.txt and in the page's JSON-LD: nothing is told to one reader and kept from another."

# The posting's state, as NVIDIA's careers site answered.
def posting.state() -> String:
  "The posting, as NVIDIA's careers site gave it on 2026-12-07: remote in the United States (US, CA, Remote), full time, posted 2026-11-25; 12+ years, strong practical Nix and nixpkgs experience; nixpkgs contributions, GPU packaging with CUDA driver and runtime compatibility, binary caches and agentic engineering workflows named as ways to stand out. It says \"Applications for this job will be accepted at least until November 29, 2026\"; on 2026-12-07 it was still listed and open to apply."

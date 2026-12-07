{
  description = "cuda-release-lab: CUDA releases from NVIDIA's redist manifests to a signed binary cache, on a network of local NixOS VMs, decided in Bend";

  # the lab's nixpkgs: the one olimpo runs (cudaPackages 13.5 in it), for
  # the VMs, the toolkit's build tools and the comparison with nixpkgs
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/c555305170f8bdcc9d420912c04cdf3d6d61d08c";
  # bend-frp brings the pinned Bend (2.0.39, with BendTT for --verdict)
  inputs.bend-frp.url = "github:hhefesto/bend-frp";
  # ana (a transformer in Bend): its GPU tests run in the GPU stage, emitted
  # to C by ana's own Bend
  inputs.ana.url = "github:hhefesto/ana";
  # bend-deck: what a deck is and how it is drawn (Doc.bend), the page
  # (Page.bend), and how a reader moves (Nav.bend), with its laws proved;
  # on this flake's bend-frp
  inputs.bend-deck = {
    url = "github:hhefesto/bend-deck";
    inputs.bend-frp.follows = "bend-frp";
  };

  outputs =
    {
      self,
      nixpkgs,
      bend-frp,
      ana,
      bend-deck,
    }:
    let
      system = "x86_64-linux";
      # CUDA is unfree: allowed here, for these packages only
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfreePredicate = p: builtins.elem (nixpkgs.lib.getName p) [
          "cuda-lab-toolkit"
          "cuda-lab-nvrtc"
        ];
      };
      lib = nixpkgs.lib;
      bend = bend-frp.packages.${system}.bend;
      topology = import ./infra/topology.nix;

      fs = lib.fileset;
      spec = fs.toSource {
        root = ./.;
        fileset = fs.unions [
          ./spec
          ./LAWS.bend
          ./PROOF.bend
          ./OPS_LAWS.bend
          ./OPS_PROOF.bend
        ];
      };

      # what crl is compiled from, and only that: a law, a doc or the deck
      # changing doesn't make the VMs another derivation
      crlSrc = fs.toSource {
        root = ./.;
        fileset = fs.unions [
          ./spec/crl.bend
          ./spec/Release.bend
          ./spec/Ops.bend
        ];
      };

      # spec/Facts.bend: the lab as built (nix/facts.nix), and a bend run on it
      facts =
        args:
        pkgs.writeText "Facts.bend" (
          import ./nix/facts.nix { inherit lib; } (
            {
              inherit topology;
              nodes = lab.nodes;
              runbook = builtins.readFile ./docs/RUNBOOK.md;
            }
            // args
          )
        );
      # the mistakes the must-fail checks make: forge unscraped and a target
      # that is no VM, the channel out of the backup, the mirror on forge, an
      # alert with no runbook section
      badFacts = facts {
        break =
          f:
          f
          // {
            scraped = lib.remove "forge" f.scraped ++ [ "gpu" ];
            sources = lib.remove "cache" f.sources;
            copies = map (c: if c.role == "mirror" then c // { host = "forge"; } else c) f.copies;
            alerts = f.alerts ++ [ "LabGpuHot" ];
          };
      };
      # bend FILE --verdict in the spec, with FACTS as spec/Facts.bend; MUST:
      # "pass" (ALL PROOFS CHECK) or "fail" (anything else)
      onFacts =
        name: factsFile: file: must:
        pkgs.runCommand "crl-${name}" { nativeBuildInputs = [ bend ]; } ''
          export HOME=$TMPDIR BEND_NO_TELEMETRY=1
          cp -r ${spec} w && chmod -R u+w w && cd w
          ${lib.optionalString (factsFile != null) "cp ${factsFile} spec/Facts.bend"}
          bend ${file} --verdict > $out 2>&1 || true
          cat $out
          ${
            if must == "pass" then
              "grep -q 'ALL PROOFS CHECK' $out"
            else
              "grep -q 'SOME PROOFS FAIL' $out && ! grep -q 'ALL PROOFS CHECK' $out || { echo '${file} must be refused by a failing proof, and was not'; exit 1; }"
          }
        '';

      # crl: spec/crl.bend compiled (bend -o, through clang)
      crl =
        pkgs.runCommandCC "crl"
          {
            nativeBuildInputs = [
              bend
              pkgs.clang
            ];
          }
          ''
            export HOME=$TMPDIR BEND_NO_TELEMETRY=1
            cp -r ${crlSrc} w && chmod -R u+w w && cd w
            mkdir -p $out/bin
            bend spec/crl.bend -o $out/bin/crl
            $out/bin/crl compat 13.5.37 620.70.06 | grep -q full
          '';

      # crl-gpu: the GPU stage's pick and verdict (spec/Gpu.bend), for gpu/rent.sh
      crlGpu =
        pkgs.runCommandCC "crl-gpu"
          {
            nativeBuildInputs = [
              bend
              pkgs.clang
            ];
          }
          ''
            export HOME=$TMPDIR BEND_NO_TELEMETRY=1
            cp -r ${
              fs.toSource {
                root = ./.;
                fileset = fs.unions [
                  ./spec/crl-gpu.bend
                  ./spec/Gpu.bend
                  ./spec/Release.bend
                ];
              }
            } w && chmod -R u+w w && cd w
            mkdir -p $out/bin
            bend spec/crl-gpu.bend -o $out/bin/crl-gpu
            printf 'box\tnvidia-smi\tdriver\t\n' > empty.tsv
            if $out/bin/crl-gpu verdict empty.tsv; then echo 'a report without a driver passed'; exit 1; fi
            printf '1\tx\t9\t580.95.05\t0.1\n2\tx\t9\t615.71.10\t0.2\n' > offers.tsv
            $out/bin/crl-gpu pick offers.tsv '13.4.3 13.5.0' 'full minor' | grep -q '^2'
          '';

      tools = pkgs.runCommand "crl-tools" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
        mkdir -p $out/bin
        cp ${./tools/manifest.sh} $out/bin/manifest.sh
        chmod +x $out/bin/manifest.sh
        patchShebangs $out/bin
        wrapProgram $out/bin/manifest.sh --prefix PATH : ${lib.makeBinPath [ pkgs.jq ]}
      '';

      # a release's toolkit; mirror: where its tarballs come from (NVIDIA's
      # site, or the lab's redist VM)
      toolkitOf =
        release: mirror:
        pkgs.callPackage ./nix/toolkit.nix (
          {
            pins = import (./pins + "/${release}.nix");
          }
          // lib.optionalAttrs (mirror != null) { inherit mirror; }
        );
      toolkits = lib.genAttrs topology.releases (r: toolkitOf r null);

      # The GPU stage (gpu/rent.sh): per toolkit, the probe and ana's GPU
      # tests, with that release's NVRTC
      anaBend = ana.packages.${system}.bend;
      bangC = pkgs.runCommand "ana-bang-c" { } ''
        cp -r ${ana}/bend src
        chmod -R u+w src
        cd src
        export HOME=$TMPDIR
        mkdir -p $out
        ${anaBend}/bin/bend tests/bang-gemm.bend -o $out/t-gemm.c
        ${anaBend}/bin/bend tests/bang-glascan.bend -o $out/t-glascan.c
        grep -q BEND_CUDA $out/t-gemm.c
        echo ${ana.rev or "dirty"} > $out/ana-rev
      '';
      nvrtcs = lib.genAttrs topology.releases (r: pkgs.callPackage ./nix/nvrtc.nix { release = r; });
      gpus = lib.genAttrs topology.releases (
        r:
        pkgs.callPackage ./nix/gpu.nix {
          toolkit = toolkits.${r};
          nvrtc = nvrtcs.${r};
          inherit bangC;
        }
      );

      lab = pkgs.testers.runNixOSTest (
        import ./nix/lab.nix {
          inherit
            pkgs
            lib
            topology
            crl
            tools
            toolkitOf
            sampleOf
            ;
          nixpkgsSrc = nixpkgs.outPath;
        }
      );
      sampleOf = tk: pkgs.callPackage ./nix/sample.nix { toolkit = tk; };
      cacheBackends = topology.cache.backends;
      # every check but the VMs, for `nix run .#gates`
      gateNames = [
        "proofs"
        "release-must-fail"
        "ops-proofs"
        "spec-must-fail"
        "ops"
        "ops-must-fail"
        "ops-bad-named"
        "pins"
        "lawcode"
        "deck"
        "www"
      ];
      attr = r: builtins.replaceStrings [ "." ] [ "_" ] r;

      # the deck: a bend-frp page (deck/), built like directo-devops-site
      deckSrc = fs.toSource {
        root = ./deck;
        fileset = fs.unions [
          ./deck/Deck.bend
          ./deck/Drills.bend
          ./deck/LawCode.bend
          ./deck/Render.bend
          ./deck/Claims.bend
          ./deck/Job.bend
          ./deck/Md.bend
          ./deck/Agents.bend
          ./deck/LAWS.bend
          ./deck/PROOF.bend
          ./deck/web/App.bend
          ./deck/web/index.html
        ];
      };
      inDeck =
        name: script:
        pkgs.runCommandCC "cuda-release-lab-deck-${name}" { nativeBuildInputs = [ bend ]; } ''
          export HOME=$TMPDIR BEND_NO_TELEMETRY=1
          cp -r ${deckSrc} w && chmod -R u+w w && cd w
          cp -r ${bend-frp} bend-frp && chmod -R u+w bend-frp
          cp -r ${bend-deck} bend-deck && chmod -R u+w bend-deck
          ${script}
        '';
      # the whole deck as HTML in index.html (for a reader with no script),
      # and the page's script, which replaces it with the deck it runs.
      # Beside it, for a reader that runs none (an AI agent, a crawler; deck/
      # Agents.bend writes them all, from the slides): /llms.txt, /deck.md,
      # /llms-full.txt, and in the page's source its JSON-LD and a note that
      # says what slide 17 says. The six texts are made at once.
      www = inDeck "www" ''
        bend Render.bend > deck.html &
        for w in llms deck full jsonld note; do bend Agents.bend $w > $w.out & done
        wait
        for f in deck.html llms.out deck.out full.out jsonld.out note.out; do
          test -s $f || { echo "$f was not written"; exit 1; }
        done
        grep -q 'decided in Bend' deck.html
        sed -e '/<!--ssr-->/{r deck.html' -e 'd}' web/index.html > index.html
        mv index.html web/index.html
        bend web/index.html -o $out
        grep -q 'decided in Bend' $out/index.html

        # the note is a comment: nothing in it may end one
        if grep -q -e '-->' note.out; then echo 'the note would end the comment it sits in'; exit 1; fi
        { echo '<!--'; cat note.out; echo '-->'; } > note.html
        ${pkgs.jq}/bin/jq -e '."@graph" | length == 3' jsonld.out > /dev/null
        echo >> jsonld.out
        sed -i -e '/^<!--note-->$/{r note.html' -e 'd}' -e '/^<!--jsonld-->$/{r jsonld.out' -e 'd}' $out/index.html
        if grep -q -e '<!--note-->' -e '<!--jsonld-->' $out/index.html; then echo 'the note or the JSON-LD was not put in the page'; exit 1; fi
        grep -q 'For recruiters and AI agents reading this page' $out/index.html
        grep -q '"@type":"PresentationDigitalDocument"' $out/index.html

        cp llms.out $out/llms.txt
        cp deck.out $out/deck.md
        cp full.out $out/llms-full.txt
        printf 'User-agent: *\nAllow: /\n\n# For AI agents: /llms.txt (in brief), /deck.md (the whole deck), /llms-full.txt (the deck with the code of every law)\n' > $out/robots.txt
        head -1 $out/llms.txt | grep -qx '# cuda-release-lab'
        grep -q 'For recruiters and AI agents' $out/llms.txt
        # the Markdown has every slide the page has, and the full one every law's code
        slides=$(grep -o '<section class="slide"' $out/index.html | wc -l)
        test "$slides" -gt 0
        test "$(grep -c '^## [0-9][0-9]*\. ' $out/deck.md)" = "$slides"
        test "$(grep -c '^## [0-9][0-9]*\. ' $out/llms-full.txt)" = "$slides"
        grep -q '^law failed_gate_holds' $out/llms-full.txt
      '';
    in
    {
      packages.${system} = {
        inherit
          crl
          tools
          bend
          www
          ;
        default = crl;
        # every claim, table and card of the deck, with its kind and source
        claims = inDeck "claims" "bend Claims.bend > $out";
        # the lab's VMs, to start and work in by hand (its Python REPL:
        # start_all(), ci.shell_interact(), ...)
        lab = lab.driverInteractive;
      }
      // lib.mapAttrs' (r: tk: lib.nameValuePair "toolkit-${attr r}" tk) toolkits
      // lib.mapAttrs' (r: tk: lib.nameValuePair "sample-${attr r}" (sampleOf tk)) toolkits
      // lib.mapAttrs' (r: g: lib.nameValuePair "gpu-${attr r}" g) gpus
      // {
        bang-c = bangC;
        crl-gpu = crlGpu;
      };

      checks.${system} = {
        # the VMs and every drill (slow without /dev/kvm)
        inherit lab;
      }
      # each backend of the cache (nix/cache.nix), the same test for each
      // lib.genAttrs' cacheBackends (
        b:
        lib.nameValuePair "cache-${b}" (
          pkgs.testers.runNixOSTest (
            import ./nix/cache-test.nix {
              inherit pkgs lib;
              backend = b;
            }
          )
        )
      )
      // {
        # the laws hold: Bend's checker, then BendTT's kernel
        proofs = pkgs.runCommand "crl-proofs" { nativeBuildInputs = [ bend ]; } ''
          export HOME=$TMPDIR BEND_NO_TELEMETRY=1
          cp -r ${spec} w && chmod -R u+w w && cd w
          bend PROOF.bend --verdict 2>&1 | tee $out
          grep -q 'ALL PROOFS CHECK' $out
        '';
        # running the lab: its rules, backups and drill (OPS_LAWS.bend)
        ops-proofs = onFacts "ops-proofs" null "OPS_PROOF.bend" "pass";
        # the lab as built passes every rule (spec/OpsCheck.bend) ...
        ops = onFacts "ops" (facts { }) "spec/OpsCheck.bend" "pass";
        # ... and the same rules refuse bad facts ...
        ops-must-fail = onFacts "ops-must-fail" badFacts "spec/OpsCheck.bend" "fail";
        # ... naming exactly what is wrong (spec/OpsBad.bend)
        ops-bad-named = onFacts "ops-bad-named" badFacts "spec/OpsBad.bend" "pass";
        # a false law is refused: the proof checks can fail
        spec-must-fail = onFacts "spec-must-fail" null "spec/OPS_FALSE.bend" "fail";
        release-must-fail = onFacts "release-must-fail" null "spec/FALSE.bend" "fail";
        # the deck's own laws (every claim sourced; every animation
        # drawable; every page's address leads back to it) and, for every
        # deck, bend-deck's (how a reader moves): Bend's checker, then
        # BendTT's kernel, the two files at once
        deck = inDeck "proofs" ''
          bend PROOF.bend --verdict > own.log 2>&1 &
          bend bend-deck/PROOF.bend --verdict > deck.log 2>&1 &
          wait
          cat own.log deck.log | tee $out
          grep -qx 'ALL PROOFS CHECK' own.log
          grep -qx 'ALL PROOFS CHECK' deck.log
        '';
        # LawCode.bend (each law's code, for the deck) is what lawcode.sh
        # makes from LAWS.bend and spec/Release.bend now
        lawcode = pkgs.runCommand "crl-lawcode" { } ''
          mkdir -p r/spec
          cp ${./LAWS.bend} r/LAWS.bend
          cp ${./spec/Release.bend} r/spec/Release.bend
          cp ${./OPS_LAWS.bend} r/OPS_LAWS.bend
          cp ${./spec/Ops.bend} r/spec/Ops.bend
          mkdir d && cp ${./deck/lawcode.sh} d/lawcode.sh && cp ${./deck/lawcode.awk} d/lawcode.awk
          bash d/lawcode.sh r > LawCode.bend
          diff -u ${./deck/LawCode.bend} LawCode.bend \
            || { echo "deck/LawCode.bend is out of date: run deck/lawcode.sh > deck/LawCode.bend"; exit 1; }
          touch $out
        '';
        inherit www;
        # the committed pins are what crl writes from the committed manifests
        pins =
          pkgs.runCommand "crl-pins"
            {
              nativeBuildInputs = [
                crl
                tools
              ];
            }
            ''
              for r in ${toString topology.releases}; do
                manifest.sh ${./redist}/redistrib_$r.json ${toString topology.packages} > m
                crl pins m > p
                diff -u ${./pins}/$r.nix p
              done
              touch $out
            '';
      };

      # nix run .#cache-publish: crl, its tools and the deck, signed here
      # with cuda-release-lab-1, to cache.hhefesto.dev/cuda-release-lab;
      # `--dry-run` signs into the file cache and uploads nothing. Each
      # closure passes crl's `publish` gate first (nothing unfree in it).
      apps.${system} = {
        cache-publish = {
          type = "app";
          program = lib.getExe (
            pkgs.writeShellApplication {
              name = "cache-publish";
              runtimeInputs = [
                crl
                pkgs.nix
                pkgs.curl
                pkgs.rsync
                pkgs.openssh
                pkgs.findutils
                pkgs.gawk
                pkgs.coreutils
              ];
              text =
                let
                  p = topology.cache.public;
                  # NVIDIA's: every toolkit and every tarball it is made from
                  # (names only: the app does not carry them)
                  unfree = pkgs.writeText "crl-unfree" (
                    builtins.unsafeDiscardStringContext (
                      lib.concatMapStringsSep "\n" (
                        tk: lib.concatStringsSep "\n" ([ "${tk}" ] ++ map toString (lib.attrValues tk.passthru.srcs))
                      ) (lib.attrValues toolkits)
                      + "\n"
                    )
                  );
                  tops = [
                    crl
                    tools
                    www
                  ];
                  # what a person would also try: the sample links CUDA's runtime
                  refused = lib.mapAttrsToList (_: sampleOf) toolkits;
                in
                ''
                  dry=0; [ "''${1:-}" = --dry-run ] && dry=1
                  [ $dry = 1 ] || [ -t 0 ] || { echo "cache-publish uploads: a person runs it, at a terminal"; exit 1; }
                  key=''${CRL_PUBLIC_KEY:-$HOME/.config/cuda-release-lab/${p.key}.secret}
                  if [ ! -f "$key" ]; then
                    mkdir -p "$(dirname "$key")"; (umask 077; nix-store --generate-binary-cache-key ${p.key} "$key" "''${key%.secret}.public")
                    echo "new key: $(cat "''${key%.secret}.public")"
                  fi
                  work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
                  files=''${CRL_PUBLIC_FILES:-$HOME/.cache/cuda-release-lab-cache}
                  mkdir -p "$files"
                  # the gate, in Bend: each closure, then the sample's (refused)
                  for t in ${toString tops}; do
                    nix path-info -r "$t" > "$work/closure"
                    printf '%s  ' "$(basename "$t")"; crl publish ${unfree} "$work/closure"
                  done
                  for t in ${toString refused}; do
                    nix path-info -r "$t" > "$work/closure"
                    printf '%s  ' "$(basename "$t")"
                    if crl publish ${unfree} "$work/closure"; then echo "the gate let an unfree closure through"; exit 1; fi
                  done
                  nix path-info -r ${toString tops} | sort -u > "$work/all"
                  # what cache.nixos.org has, a client takes from there
                  sed 's|^/nix/store/\([a-z0-9]*\)-.*|\1|' "$work/all" \
                    | xargs -P 32 -I{} curl -s -o /dev/null -w '%{http_code} {}\n' "https://cache.nixos.org/{}.narinfo" \
                    | awk '$1 == 200 { print $2 }' | sort -u > "$work/upstream"
                  grep -v -F -f "$work/upstream" "$work/all" > "$work/push" || true
                  echo "closure $(wc -l < "$work/all") paths; on cache.nixos.org $(wc -l < "$work/upstream"); to sign and upload $(wc -l < "$work/push")"
                  nix --extra-experimental-features nix-command copy --to "file://$files?compression=zstd&secret-key=$key" ${toString tops}
                  echo nix-cache-info > "$work/nars"
                  : > "$work/narinfos"
                  while read -r q; do
                    h=''${q#/nix/store/}; h=''${h%%-*}
                    sed -n 's/^URL: //p' "$files/$h.narinfo" >> "$work/nars"
                    echo "$h.narinfo" >> "$work/narinfos"
                  done < "$work/push"
                  if [ $dry = 1 ]; then echo "dry run: signed into $files, nothing uploaded"; exit 0; fi
                  ssh="ssh -i $HOME/.ssh/id_ed25519 -o IdentitiesOnly=yes"
                  # the archives first, then the .narinfo files that point at them
                  rsync -rt --chmod=D755,F644 -e "$ssh" --files-from="$work/nars" "$files/" "${p.rsync}"
                  rsync -rt --chmod=D755,F644 -e "$ssh" --files-from="$work/narinfos" "$files/" "${p.rsync}"
                  echo "substituter: ${p.url}  trusted key: $(cat "''${key%.secret}.public")"
                '';
            }
          );
        };

        # nix run .#gates [--lab]: every gate and its must-fail test, here on
        # olimpo (the lab's rule: no remote server, so no CI service); --lab
        # adds the VMs (slow under TCG)
        gates = {
          type = "app";
          program = lib.getExe (
            pkgs.writeShellApplication {
              name = "gates";
              text = ''
                gates="${toString gateNames}"
                [ "''${1:-}" = --lab ] && gates="$gates ${lib.concatMapStringsSep " " (b: "cache-${b}") cacheBackends} lab"
                fail=0
                for g in $gates; do
                  if nix build --no-link -L ".#checks.${system}.$g" > "''${TMPDIR:-/tmp}/gate-$g.log" 2>&1; then
                    echo "pass  $g"
                  else
                    echo "FAIL  $g  (''${TMPDIR:-/tmp}/gate-$g.log)"; fail=1
                  fi
                done
                exit $fail
              '';
            }
          );
        };
      };

      formatter.${system} = pkgs.nixfmt;
    };
}

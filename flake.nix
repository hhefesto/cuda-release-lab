{
  description = "cuda-release-lab: CUDA releases from NVIDIA's redist manifests to a signed binary cache, on a network of local NixOS VMs, decided in Bend";

  # the lab's nixpkgs: the one olimpo runs (cudaPackages 13.5 in it), for
  # the VMs, the toolkit's build tools and the comparison with nixpkgs
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/c555305170f8bdcc9d420912c04cdf3d6d61d08c";
  # bend-frp brings the pinned Bend (2.0.39, with BendTT for --verdict)
  inputs.bend-frp.url = "github:hhefesto/bend-frp";

  outputs =
    { self, nixpkgs, bend-frp }:
    let
      system = "x86_64-linux";
      # CUDA is unfree: allowed here, for these packages only
      pkgs = import nixpkgs {
        inherit system;
        config.allowUnfreePredicate = p: builtins.elem (nixpkgs.lib.getName p) [ "cuda-lab-toolkit" ];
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
        ];
      };

      # crl: spec/crl.bend compiled (bend -o, through clang)
      crl = pkgs.runCommandCC "crl"
        {
          nativeBuildInputs = [
            bend
            pkgs.clang
          ];
        }
        ''
          export HOME=$TMPDIR BEND_NO_TELEMETRY=1
          cp -r ${spec} w && chmod -R u+w w && cd w
          mkdir -p $out/bin
          bend spec/crl.bend -o $out/bin/crl
          $out/bin/crl compat 13.5.37 620.70.06 | grep -q full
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
          { pins = import (./pins + "/${release}.nix"); } // lib.optionalAttrs (mirror != null) { inherit mirror; }
        );
      toolkits = lib.genAttrs topology.releases (r: toolkitOf r null);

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
      attr = r: builtins.replaceStrings [ "." ] [ "_" ] r;

      # the deck: a bend-frp page (deck/), built like directo-devops-site
      deckSrc = fs.toSource {
        root = ./deck;
        fileset = fs.unions [
          ./deck/Nav.bend
          ./deck/Doc.bend
          ./deck/Deck.bend
          ./deck/Drills.bend
          ./deck/LawCode.bend
          ./deck/Render.bend
          ./deck/Claims.bend
          ./deck/LAWS.bend
          ./deck/PROOF.bend
          ./deck/proof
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
          ${script}
        '';
      # the whole deck as HTML in index.html (for a reader with no script),
      # and the page's script, which replaces it with the deck it runs
      www = inDeck "www" ''
        bend Render.bend > deck.html
        grep -q 'decided in Bend' deck.html
        sed -e '/<!--ssr-->/{r deck.html' -e 'd}' web/index.html > index.html
        mv index.html web/index.html
        bend web/index.html -o $out
        grep -q 'decided in Bend' $out/index.html
      '';
    in
    {
      packages.${system} =
        {
          inherit crl tools bend www;
          default = crl;
          # every claim, table and card of the deck, with its kind and source
          claims = inDeck "claims" "bend Claims.bend > $out";
          # the lab's VMs, to start and work in by hand (its Python REPL:
          # start_all(), ci.shell_interact(), ...)
          lab = lab.driverInteractive;
        }
        // lib.mapAttrs' (r: tk: lib.nameValuePair "toolkit-${attr r}" tk) toolkits
        // lib.mapAttrs' (r: tk: lib.nameValuePair "sample-${attr r}" (sampleOf tk)) toolkits;

      checks.${system} = {
        # the VMs and every drill (slow without /dev/kvm)
        inherit lab;
        # the laws hold: Bend's checker, then BendTT's kernel
        proofs = pkgs.runCommand "crl-proofs" { nativeBuildInputs = [ bend ]; } ''
          export HOME=$TMPDIR BEND_NO_TELEMETRY=1
          cp -r ${spec} w && chmod -R u+w w && cd w
          bend PROOF.bend --verdict 2>&1 | tee $out
          grep -q 'ALL PROOFS CHECK' $out
        '';
        # the deck's own laws (navigation; every claim sourced; every
        # animation drawable), and every module checks
        deck = inDeck "proofs" ''
          bend PROOF.bend --verdict 2>&1 | tee $out
          grep -q 'ALL PROOFS CHECK' $out
        '';
        # LawCode.bend (each law's code, for the deck) is what lawcode.sh
        # makes from LAWS.bend and spec/Release.bend now
        lawcode = pkgs.runCommand "crl-lawcode" { } ''
          mkdir -p r/spec
          cp ${./LAWS.bend} r/LAWS.bend
          cp ${./spec/Release.bend} r/spec/Release.bend
          mkdir d && cp ${./deck/lawcode.sh} d/lawcode.sh && cp ${./deck/lawcode.awk} d/lawcode.awk
          bash d/lawcode.sh r > LawCode.bend
          diff -u ${./deck/LawCode.bend} LawCode.bend \
            || { echo "deck/LawCode.bend is out of date: run deck/lawcode.sh > deck/LawCode.bend"; exit 1; }
          touch $out
        '';
        inherit www;
        # the committed pins are what crl writes from the committed manifests
        pins = pkgs.runCommand "crl-pins" { nativeBuildInputs = [ crl tools ]; } ''
          for r in ${toString topology.releases}; do
            manifest.sh ${./redist}/redistrib_$r.json ${toString topology.packages} > m
            crl pins m > p
            diff -u ${./pins}/$r.nix p
          done
          touch $out
        '';
      };

      formatter.${system} = pkgs.nixfmt;
    };
}

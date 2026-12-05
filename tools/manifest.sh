#!/usr/bin/env bash
# manifest.sh JSON [PKG...]: NVIDIA's redistrib_X.Y.Z.json as the lines crl
# reads (spec/Release.bend, "Manifests"), linux-x86_64 only, and only the
# packages named (all if none):
#   release <TAB> 13.5.0 <TAB> 2026-11-04
#   pkg <TAB> cuda_nvcc <TAB> 13.5.37 <TAB> <relative_path> <TAB> <sha256> <TAB> <size>
set -euo pipefail
json=$1; shift
want=$(printf '%s\n' "$@" | jq -R . | jq -sc 'map(select(. != ""))')
jq -r --argjson want "$want" '
  "release\t\(.release_label)\t\(.release_date)",
  (to_entries[]
   | select(.value | type == "object")
   | select(.value["linux-x86_64"] != null)
   | select(($want | length) == 0 or (.key as $k | $want | any(.[]; . == $k)))
   | "pkg\t\(.key)\t\(.value.version)\t\(.value["linux-x86_64"].relative_path)\t\(.value["linux-x86_64"].sha256)\t\(.value["linux-x86_64"].size)")
' "$json"

#!/usr/bin/env bash
# The GPU stage on rented vast.ai boxes. A thin shim: the programs are
# nix/gpu.nix's, the box pick and the verdict are Bend (spec/Gpu.bend:
# `crl-gpu pick`, `crl-gpu verdict`), the box runs gpu/box.sh.
#
#   gpu/rent.sh prep        build, bundle, pick the offers; rents nothing
#   RENT_OK=yes gpu/rent.sh go
#                           prep, then rent the boxes, run, fetch the
#                           reports, destroy the boxes, judge the reports
#
# Two boxes (the user, 12-05: two, cheapest, faster than olimpo's RX 580,
# two hours at most, as short as possible):
#   A  a driver that runs 13.4 with every feature and 13.5 only under minor
#      version compatibility ("full minor")
#   B  a driver older than R580: every 13.x refused ("refused refused")
# Each box is destroyed as soon as its report is back, and by a watchdog
# after CAP minutes whatever happens.
set -u
cd "$(dirname "$0")/.."
LAB=$PWD
O=${OUT:-/tmp/crl-gpu}
mkdir -p "$O"
V=$HOME/.local/share/vastai-venv/bin/vastai
CAP=${CAP:-45}
RELS="13.4.3 13.5.0"
IMG=nvidia/cuda:12.4.1-base-ubuntu22.04
# no CUDA requirement check by the image: the R550 box must start too
ENV="-e NVIDIA_DISABLE_REQUIRE=1 -e NVIDIA_DRIVER_CAPABILITIES=compute,utility"
# faster than olimpo's RX 580 (6.2 TFLOPS FP32), and a sane network
Q='num_gpus=1 compute_cap>=750 compute_cap<=890 total_flops>7 reliability>0.97 verified=true rentable=true disk_space>=20 inet_up>=100 inet_down>=200'
SO="-o StrictHostKeyChecking=accept-new -o ConnectTimeout=20 -o ServerAliveInterval=20 -o BatchMode=yes"
say() { echo "$(date '+%F %T') $*" | tee -a "$O/rent.log"; }

prep() {
  say "build: the programs for $RELS, crl"
  GPUS=$(nix build --no-link --print-out-paths "$LAB#gpu-13_4_3" "$LAB#gpu-13_5_0") || { say "build failed"; exit 1; }
  CRL=$(nix build --no-link --print-out-paths "$LAB#crl-gpu")/bin/crl-gpu || { say "crl-gpu build failed"; exit 1; }
  set -- $GPUS
  # the bundle: the programs' closure, box.sh, crl-gpu/REL -> the programs
  rm -rf "$O/root" && mkdir -p "$O/root/crl-gpu/rels"
  ln -s "$1" "$O/root/crl-gpu/rels/13.4.3"
  ln -s "$2" "$O/root/crl-gpu/rels/13.5.0"
  cp gpu/box.sh "$O/root/crl-gpu/box.sh"
  # gzip: every box has it
  tar cf - $(nix-store -qR $GPUS) 2>/dev/null | gzip -6 > "$O/store.tar.gz"
  tar cf - -C "$O/root" crl-gpu | gzip > "$O/crl-gpu.tar.gz"
  say "bundle: $(du -h "$O/store.tar.gz" | cut -f1), box.sh and the links"
  # the same box.sh on olimpo (no NVIDIA GPU): every row there, and crl
  # must refuse a report without a driver
  bash gpu/box.sh "$O/root/crl-gpu/rels" > "$O/olimpo.tsv"
  if "$CRL" verdict "$O/olimpo.tsv" > "$O/olimpo.verdict" 2>&1; then say "crl passed a report with no GPU"; exit 1; fi
  grep -q 'no driver version' "$O/olimpo.verdict" || { say "unexpected: $(tail -n 1 "$O/olimpo.verdict")"; exit 1; }
  say "olimpo dry run: $(wc -l < "$O/olimpo.tsv") rows; crl refuses it (no driver), as it must"
  $V search offers "$Q" -o dph_total --raw \
    | jq -r '.[] | select(((.geolocation // "") | test("China|CN")) | not) | [.id, .gpu_name, .total_flops, .driver_version, .dph_total, .geolocation] | @tsv' \
    > "$O/offers.tsv"
  A=$("$CRL" pick "$O/offers.tsv" "$RELS" "full minor") || { say "no offer for box A"; exit 1; }
  B=$("$CRL" pick "$O/offers.tsv" "$RELS" "refused refused") || { say "no offer for box B"; exit 1; }
  say "box A (full minor): $(echo "$A" | cut -f1-5 | tr '\t' ' ')"
  say "box B (refused):    $(echo "$B" | cut -f1-5 | tr '\t' ' ')"
  credit=$($V show user --raw | jq -r .credit)
  say "credit \$$credit; both boxes \$$(printf '%s\n%s\n' "$A" "$B" | awk -F'\t' '{s += $5} END {printf "%.3f", s}')/h"
}

# one box: rent, run box.sh, fetch the report, destroy
gone() {
  local i
  for i in "$@"; do
    $V destroy instance "$i" -y >> "$O/rent.log" 2>&1
    sleep 3
    if $V show instances --raw 2>/dev/null | jq -r '.[].id' | grep -qx "$i"; then say "STILL LISTED: $i"; else say "destroyed $i"; fi
  done
}
run_box() {
  local name=$1 off=$2 id iid j st host port i
  id=$(echo "$off" | cut -f1)
  local out
  out=$($V create instance "$id" --image "$IMG" --env "$ENV" --disk 16 --ssh --direct --label "crl-gpu-$name" --raw 2>&1)
  iid=$(echo "$out" | grep -o '"new_contract": *[0-9]*' | grep -o '[0-9]*$')
  [ -n "$iid" ] || { say "$name: create failed: $out"; return 1; }
  echo "$iid" > "$O/$name.instance"
  say "$name: rented vast $iid (offer $id)"
  ( sleep $((CAP * 60)); echo "$(date '+%F %T') watchdog: $CAP min, destroying $iid" >> "$O/rent.log"; $V destroy instance "$iid" -y >> "$O/rent.log" 2>&1 ) &
  local wd=$!
  for i in $(seq 1 45); do
    j=$($V show instance "$iid" --raw 2>/dev/null | jq 'if type == "array" then .[0] else . end' 2>/dev/null)
    st=$(echo "$j" | jq -r '.actual_status // empty' 2>/dev/null)
    [ "$st" = running ] && break
    sleep 10
  done
  [ "$st" = running ] || { say "$name: not running after 7.5 min ($st)"; gone "$iid"; kill $wd; return 1; }
  host=$(echo "$j" | jq -r '.public_ipaddr // empty' | tr -d ' \n')
  port=$(echo "$j" | jq -r '.ports["22/tcp"][0].HostPort // empty')
  if [ -z "$host" ] || [ -z "$port" ] || ! ssh $SO -p "$port" "root@$host" true 2>/dev/null; then
    host=$(echo "$j" | jq -r .ssh_host) port=$(echo "$j" | jq -r .ssh_port)
  fi
  for i in $(seq 1 20); do ssh $SO -p "$port" "root@$host" true 2>/dev/null && break; sleep 10; done
  local box="ssh $SO -p $port root@$host"
  $box true || { say "$name: no ssh"; gone "$iid"; kill $wd; return 1; }
  say "$name: ssh $host:$port; uploading"
  $box 'gzip -dc | tar xf - -C /' < "$O/store.tar.gz" || { say "$name: upload failed"; gone "$iid"; kill $wd; return 1; }
  $box 'tar xzf - -C /root' < "$O/crl-gpu.tar.gz"
  say "$name: running box.sh"
  timeout 1800 $box 'bash /root/crl-gpu/box.sh /root/crl-gpu/rels' > "$O/$name.tsv" 2> "$O/$name.err"
  say "$name: report $(wc -l < "$O/$name.tsv") rows"
  gone "$iid"
  kill $wd 2>/dev/null
}

case "${1:-}" in
  prep)
    prep
    ;;
  go)
    [ "${RENT_OK:-}" = yes ] || { echo "rent.sh go rents GPU boxes: run it with RENT_OK=yes, after the user's OK"; exit 2; }
    prep
    trap 'for f in "$O"/A.instance "$O"/B.instance; do [ -s "$f" ] && gone "$(cat "$f")"; done; exit 1' INT TERM
    rm -f "$O/A.instance" "$O/B.instance" "$O/A.tsv" "$O/B.tsv"
    run_box A "$A" &
    pa=$!
    run_box B "$B" &
    pb=$!
    wait $pa $pb
    # anything still rented by this run: gone
    for f in "$O/A.instance" "$O/B.instance"; do
      [ -s "$f" ] && $V show instances --raw 2>/dev/null | jq -r '.[].id' | grep -qx "$(cat "$f")" && gone "$(cat "$f")"
    done
    ok=0
    for n in A B; do
      say "verdict $n:"
      "$CRL" verdict "$O/$n.tsv" 2>&1 | tee "$O/$n.verdict" | tee -a "$O/rent.log"
      [ "${PIPESTATUS[0]}" = 0 ] || ok=1
    done
    exit $ok
    ;;
  *)
    echo "usage: gpu/rent.sh prep | RENT_OK=yes gpu/rent.sh go"
    exit 2
    ;;
esac

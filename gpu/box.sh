#!/usr/bin/env bash
# Runs on a rented box (gpu/rent.sh copies it there): every program of every
# release in DIR (DIR/REL/bin, from nix/gpu.nix), one report row a line, the
# fields split by tabs. It decides nothing: spec/Gpu.bend (`crl gpu`) reads
# the report and judges it against the rules.
set -u
D=${1:?usage: box.sh DIR}
W=$(mktemp -d)

# the driver's libraries and nothing else of the box's: the programs' glibc
# is Nix's
L=$W/driver
mkdir -p "$L"
for f in /usr/lib/x86_64-linux-gnu/libcuda.so* /usr/lib/x86_64-linux-gnu/libnvidia-*.so* \
  /usr/lib64/libcuda.so* /usr/lib64/libnvidia-*.so*; do
  [ -e "$f" ] && ln -sf "$f" "$L/"
done
export LD_LIBRARY_PATH=$L

row() { printf '%s\t%s\t%s\t%s\n' "$@"; }
q() { nvidia-smi --query-gpu="$1" --format=csv,noheader 2>/dev/null | head -n 1; }
row box nvidia-smi driver "$(q driver_version)"
row box nvidia-smi gpu "$(q name)"
row box nvidia-smi memory "$(q memory.total)"
row box libcuda found "$(ls "$L" | grep -c '^libcuda\.so')"
rels=$(ls "$D" | sort -V | paste -sd' ')
row box release list "$rels"

for r in $rels; do
  for p in probe-sass probe-ptx; do
    timeout 120 "$D/$r/bin/$p" > "$W/$r-$p.out" 2>&1
    rc=$?
    sed "s/^/$r\t$p\t/" "$W/$r-$p.out"
    row "$r" "$p" rc "$rc"
  done
  for t in gemm glascan; do
    # a copy, not a link: the runtime writes its compiled program beside
    # the binary it runs as (/proc/self/exe + .gpu)
    w=$W/$r
    mkdir -p "$w"
    cp "$D/$r/bin/bang-$t" "$w/"
    chmod u+w "$w/bang-$t"
    s=$(date +%s)
    timeout 300 "$w/bang-$t" +RTS --gpu-build -RTS > "$w/$t.build" 2>&1
    brc=$?
    row "$r" "bang-$t" build_rc "$brc"
    row "$r" "bang-$t" build_says "$(tail -n 1 "$w/$t.build" | tr '\t' ' ')"
    if [ "$brc" = 0 ] && [ -s "$w/bang-$t.gpu" ]; then b=yes; else b=no; fi
    row "$r" "bang-$t" built "$b"
    row "$r" "bang-$t" build_secs "$(($(date +%s) - s))"
    s=$(date +%s)
    timeout 900 "$w/bang-$t" gpu +RTS --gpu 4GB -RTS > "$w/$t.log" 2>&1
    rc=$?
    row "$r" "bang-$t" rc "$rc"
    row "$r" "bang-$t" secs "$(($(date +%s) - s))"
    if grep -q '^ok bang-.*bit for bit' "$w/$t.log"; then ok=yes; else ok=no; fi
    row "$r" "bang-$t" ok "$ok"
    row "$r" "bang-$t" says "$(tail -n 1 "$w/$t.log" | tr '\t' ' ')"
    grep -E 'FAIL|differs' "$w/$t.log" | head -n 5 | tr '\t' ' ' | while read -r l; do row "$r" "bang-$t" fail "$l"; done
  done
done
row box done at "$(date -u +%FT%TZ)"

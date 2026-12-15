#!/usr/bin/env bash
# Smoke test process-top — fixture ps, tanpa bergantung proses nyata.
set -uo pipefail

DIR="$(cd "$(dirname "$0")/.." && pwd)"
BIN="$DIR/process-top"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

PASS=0
FAIL=0
ok() { PASS=$((PASS + 1)); printf 'ok   %s\n' "$1"; }
bad() { FAIL=$((FAIL + 1)); printf 'FAIL %s\n' "$1"; }
check() { # check <nama> <kondisi...>
    local name="$1"; shift
    if "$@"; then ok "$name"; else bad "$name"; fi
}

cat > "$TMP/ps.txt" <<'EOF'
    101       1 root      55.0  2.0   204800    02:00:00 heavy-worker
    102       1 hamdan    12.5  8.0  1048576  1-03:00:00 firefox
    103       1 hamdan     0.5  0.1     8192       10:30 bash
    104       1 root       0.0  0.0     1024       00:05 systemd
    105       1 hamdan    12.5  1.0    51200       45:00 code
EOF

run() { "$BIN" --input "$TMP/ps.txt" --no-color "$@"; }

out="$(run)"; rc=$?
check "exit 0 saat ada hasil" test "$rc" -eq 0
check "header tampil" grep -q "COMMAND" <<< "$out"
first="$(sed -n '2p' <<< "$out")"
check "sort cpu default: heavy-worker pertama" grep -q "heavy-worker" <<< "$first"
check "RSS human-readable (200.0 MiB)" grep -q "200.0 MiB" <<< "$out"
check "RSS GiB (1.0 GiB)" grep -q "1.0 GiB" <<< "$out"

out="$(run --sort mem)"
first="$(sed -n '2p' <<< "$out")"
check "sort mem: firefox pertama" grep -q "firefox" <<< "$first"

out="$(run --sort rss)"
first="$(sed -n '2p' <<< "$out")"
check "sort rss: firefox pertama" grep -q "firefox" <<< "$first"

out="$(run --sort pid --no-header)"
first="$(sed -n '1p' <<< "$out")"
check "sort pid + no-header: pid 101 pertama" grep -q "101" <<< "$first"
lines="$(wc -l <<< "$out")"
check "no-header: 5 baris" test "$lines" -eq 5

out="$(run --sort name --no-header)"
first="$(sed -n '1p' <<< "$out")"
check "sort name: bash pertama" grep -q "bash" <<< "$first"

out="$(run --sort time --no-header)"
first="$(sed -n '1p' <<< "$out")"
check "sort time: firefox (1 hari+) pertama" grep -q "firefox" <<< "$first"

out="$(run -n 2 --no-header)"
lines="$(wc -l <<< "$out")"
check "limit 2" test "$lines" -eq 2

out="$(run -n 0 --no-header)"
lines="$(wc -l <<< "$out")"
check "limit 0 = semua" test "$lines" -eq 5

out="$(run --user hamdan --no-header)"
lines="$(wc -l <<< "$out")"
check "filter user hamdan: 3 baris" test "$lines" -eq 3
# shellcheck disable=SC2016  # $1/$2 memang buat bash -c di dalam
check "filter user: root tidak tampil" bash -c '! grep -q root <<< "$1"' _ "$out"

out="$(run --name FIRE --no-header)"
check "filter name case-insensitive" grep -q "firefox" <<< "$out"
lines="$(wc -l <<< "$out")"
check "filter name: 1 baris" test "$lines" -eq 1

out="$(run --min-cpu 12.5 --no-header)"
lines="$(wc -l <<< "$out")"
check "min-cpu 12.5: 3 baris (termasuk yang sama)" test "$lines" -eq 3

run --user tidakada >/dev/null 2>&1; rc=$?
check "tidak ada yang cocok exit 1" test "$rc" -eq 1

out="$(run --json)"; rc=$?
check "json exit 0" test "$rc" -eq 0
check "json valid + isi benar" python3 -c '
import json, sys
data = json.loads(sys.stdin.read())
assert len(data) == 5, data
assert data[0]["command"] == "heavy-worker"
assert data[0]["cpu_percent"] == 55.0
ff = [d for d in data if d["command"] == "firefox"][0]
assert ff["rss_kib"] == 1048576
assert ff["elapsed_seconds"] == 86400 + 3 * 3600
assert ff["user"] == "hamdan"
' <<< "$out"

out="$(run --user tidakada --json 2>/dev/null)"; rc=$?
# shellcheck disable=SC2016  # $1/$2 memang buat bash -c di dalam
check "json kosong [] + exit 1" bash -c 'test "$1" = "[]" && test "$2" -eq 1' _ "$out" "$rc"

out="$(run --color)"
check "warna: cpu >= 50 merah" grep -q $'\033\[1;31m' <<< "$out"
check "warna: cpu >= 10 kuning" grep -q $'\033\[1;33m' <<< "$out"

out="$("$BIN" --input "$TMP/ps.txt" --no-color --watch 0.1 --iterations 2)"
count="$(grep -c "heavy-worker" <<< "$out")"
check "watch 2 iterasi tampil 2x" test "$count" -eq 2

"$BIN" --sort ngawur >/dev/null 2>&1; rc=$?
check "sort ngawur exit 2" test "$rc" -eq 2
"$BIN" -n -1 >/dev/null 2>&1; rc=$?
check "limit negatif exit 2" test "$rc" -eq 2
"$BIN" --min-cpu abc >/dev/null 2>&1; rc=$?
check "min-cpu bukan angka exit 2" test "$rc" -eq 2
"$BIN" --input "$TMP/tidak-ada.txt" >/dev/null 2>&1; rc=$?
check "input hilang exit 2" test "$rc" -eq 2
"$BIN" --json --watch 1 >/dev/null 2>&1; rc=$?
check "json+watch exit 2" test "$rc" -eq 2
"$BIN" --opsi-ngawur >/dev/null 2>&1; rc=$?
check "opsi ngawur exit 2" test "$rc" -eq 2

out="$("$BIN" --help)"; rc=$?
# shellcheck disable=SC2016  # $1/$2 memang buat bash -c di dalam
check "--help exit 0 + ada contoh opsi" bash -c 'test "$2" -eq 0 && grep -q -- "--sort" <<< "$1"' _ "$out" "$rc"
out="$("$BIN" --version)"
check "--version" grep -q "process-top 1.0.0" <<< "$out"

# Data nyata: tanpa --input, harus jalan di mesin ini.
out="$("$BIN" -n 3 --no-color)"; rc=$?
check "data nyata ps exit 0" test "$rc" -eq 0
out="$("$BIN" -n 3 --json)"
check "data nyata json valid" python3 -c '
import json, sys
data = json.loads(sys.stdin.read())
assert 1 <= len(data) <= 3
assert all("pid" in d and "command" in d for d in data)
' <<< "$out"

printf '\n%d lolos, %d gagal\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]

#!/bin/sh
# smoke.sh — end-to-end check of apass (agent passport cards).
#   BIN=./target/apass scripts/smoke.sh
set -eu

BIN="${BIN:-./target/apass}"
TMP="${TMPDIR:-/tmp}/apass-smoke.$$"
mkdir -p "$TMP"
trap 'rm -rf "$TMP"' EXIT

fail() { echo "SMOKE FAIL: $*" >&2; exit 1; }

[ -x "$BIN" ] || fail "no binary at $BIN (build: blood build apass.main -o target/apass)"

echo "[1] new: create a card"
"$BIN" new --name "Forgessa" --id forgessa --role "App Builder" --org "Information search" \
  --profile forgessa --tools "bsvg,agent-sidecar,bgraph" --caps "fs,net,proc" \
  --endpoint "unix:/run/tadd.sock" --model "deepseek-v4.1-flash" \
  --note "App builder agent: turns museum finds into working Blood repositories, with tests and releases." \
  -o "$TMP/forgessa.vcf" > "$TMP/new.txt" || fail "apass new failed"
grep -q 'wrote .*forgessa.vcf' "$TMP/new.txt" || fail "new output: $(cat "$TMP/new.txt")"
grep -q '^BEGIN:VCARD$' "$TMP/forgessa.vcf" || fail "no BEGIN:VCARD"
grep -q '^VERSION:4.0$' "$TMP/forgessa.vcf" || fail "no VERSION:4.0"
grep -q '^FN:Forgessa$' "$TMP/forgessa.vcf" || fail "no FN"
grep -q '^UID:urn:agent:forgessa$' "$TMP/forgessa.vcf" || fail "no UID"
grep -q '^X-AGENT-TOOLS:bsvg,agent-sidecar,bgraph$' "$TMP/forgessa.vcf" || fail "no tools"
grep -q '^X-AGENT-CHECKSUM:FNV1A64:[0-9a-f]\{16\}$' "$TMP/forgessa.vcf" || fail "no checksum"
grep -q '^END:VCARD$' "$TMP/forgessa.vcf" || fail "no END:VCARD"
# long NOTE must be folded at 75 octets
awk 'length($0) > 75 { bad=1 } END { exit bad }' "$TMP/forgessa.vcf" || fail "line longer than 75 octets"

echo "[2] show and json"
"$BIN" show "$TMP/forgessa.vcf" > "$TMP/show.txt" || fail "show"
grep -q '^FN: Forgessa$' "$TMP/show.txt" || fail "show FN"
grep -q '^X-AGENT-ROLE' "$TMP/show.txt" && fail "unexpected key"
grep -q '^TITLE: App Builder$' "$TMP/show.txt" || fail "show TITLE"
grep -q '^X-AGENT-NOTE: App builder agent' "$TMP/show.txt" || fail "show NOTE unfolded"
"$BIN" json "$TMP/forgessa.vcf" > "$TMP/card.json" || fail "json"
grep -q '"FN":"Forgessa"' "$TMP/card.json" || fail "json FN: $(cat "$TMP/card.json")"
grep -q '"UID":"urn:agent:forgessa"' "$TMP/card.json" || fail "json UID"
grep -q '"checksum":"[0-9a-f]\{16\}"' "$TMP/card.json" || fail "json checksum"

echo "[3] verify: valid card passes, tampered card fails"
"$BIN" verify "$TMP/forgessa.vcf" | grep -q '^ok: Forgessa' || fail "verify valid"
sed 's/--caps\|fs,net,proc/fs,net,proc,gpu/' "$TMP/forgessa.vcf" > /dev/null 2>&1 || true
sed 's/X-AGENT-CAPS:fs,net,proc/X-AGENT-CAPS:fs,net/' "$TMP/forgessa.vcf" > "$TMP/tampered.vcf"
RC=0
"$BIN" verify "$TMP/tampered.vcf" > /dev/null 2> "$TMP/err" || RC=$?
[ "$RC" -eq 1 ] || fail "tampered verify exit $RC, want 1"
grep -q 'checksum mismatch' "$TMP/err" || fail "tamper message: $(cat "$TMP/err")"

echo "[4] sign: re-signing fixes the checksum"
"$BIN" sign "$TMP/tampered.vcf" | grep -q '^signed ' || fail "sign"
"$BIN" verify "$TMP/tampered.vcf" | grep -q '^ok: ' || fail "verify after sign"

echo "[5] errors are explained"
RC=0
"$BIN" new -o "$TMP/x.vcf" > /dev/null 2>&1 || RC=$?
[ "$RC" -eq 2 ] || fail "missing args exit $RC, want 2"
RC=0
"$BIN" verify "$TMP/missing.vcf" > /dev/null 2> "$TMP/err2" || RC=$?
[ "$RC" -eq 1 ] || fail "missing file exit $RC, want 1"
grep -q 'cannot read' "$TMP/err2" || fail "missing file message: $(cat "$TMP/err2")"
printf 'not a card\n' > "$TMP/bad.vcf"
RC=0
"$BIN" verify "$TMP/bad.vcf" > /dev/null 2> "$TMP/err3" || RC=$?
[ "$RC" -eq 1 ] || fail "bad card exit $RC, want 1"
grep -q 'not a vCard' "$TMP/err3" || fail "bad card message: $(cat "$TMP/err3")"

echo "SMOKE OK (apass: new, show, json, verify, tamper detection, sign, folding, errors)"

#!/bin/sh
# smoke.sh — end-to-end check of apass (agent passport cards), including ANS fields.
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
"$BIN" verify "$TMP/forgessa.vcf" 2> "$TMP/note" | grep -q '^ok: Forgessa' || fail "verify valid"
grep -qi 'not authentication' "$TMP/note" || fail "verify must warn that the checksum is integrity, not authentication: $(cat "$TMP/note")"
sed 's/X-AGENT-CAPS:fs,net,proc/X-AGENT-CAPS:fs,net/' "$TMP/forgessa.vcf" > "$TMP/tampered.vcf"
RC=0
"$BIN" verify "$TMP/tampered.vcf" > /dev/null 2> "$TMP/err" || RC=$?
[ "$RC" -eq 1 ] || fail "tampered verify exit $RC, want 1"
grep -q 'checksum mismatch' "$TMP/err" || fail "tamper message: $(cat "$TMP/err")"

echo "[4] sign: re-signing fixes the checksum"
"$BIN" sign "$TMP/tampered.vcf" | grep -q '^signed ' || fail "sign"
"$BIN" verify "$TMP/tampered.vcf" 2>/dev/null | grep -q '^ok: ' || fail "verify after sign"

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

echo "[6] ANS fields: new -> show -> json -> verify round-trip"
"$BIN" new --name "PLC Service Agent" --id plc-service --role "PLC diagnostics agent" \
  --caps "modbus-read,diagnostics" --endpoint "redoubt://plant-7/unit-1" \
  --ans "ans://v1.0.0.plc-service.example.com" --domain "example.com" \
  --expires "2099-01-01" -o "$TMP/ans.vcf" > /dev/null || fail "new with ANS flags"
grep -q '^X-AGENT-ANS:ans://v1.0.0.plc-service.example.com$' "$TMP/ans.vcf" || fail "no X-AGENT-ANS"
grep -q '^X-AGENT-DOMAIN:example.com$' "$TMP/ans.vcf" || fail "no X-AGENT-DOMAIN"
grep -q '^X-AGENT-EXPIRES:2099-01-01$' "$TMP/ans.vcf" || fail "no X-AGENT-EXPIRES"
"$BIN" show "$TMP/ans.vcf" > "$TMP/ans.show" || fail "show ANS"
grep -q '^X-AGENT-ANS: ans://v1.0.0.plc-service.example.com$' "$TMP/ans.show" || fail "show ANS field"
grep -q '^X-AGENT-DOMAIN: example.com$' "$TMP/ans.show" || fail "show DOMAIN field"
grep -q '^X-AGENT-EXPIRES: 2099-01-01$' "$TMP/ans.show" || fail "show EXPIRES field"
"$BIN" json "$TMP/ans.vcf" > "$TMP/ans.json" || fail "json ANS"
grep -q '"X-AGENT-ANS":"ans://v1.0.0.plc-service.example.com"' "$TMP/ans.json" || fail "json ANS"
grep -q '"X-AGENT-DOMAIN":"example.com"' "$TMP/ans.json" || fail "json DOMAIN"
grep -q '"X-AGENT-EXPIRES":"2099-01-01"' "$TMP/ans.json" || fail "json EXPIRES"
"$BIN" verify "$TMP/ans.vcf" > "$TMP/ans.verify" 2> "$TMP/ans.err" || fail "verify ANS card"
grep -q '^ok: PLC Service Agent' "$TMP/ans.verify" || fail "verify ANS output"
grep -qi 'not authentication' "$TMP/ans.err" || fail "missing integrity-not-authentication note"

echo "[7] expired card is rejected (exit 1, message says expired)"
"$BIN" new --name "Old Agent" --id old-agent --expires "2020-01-01" -o "$TMP/expired.vcf" > /dev/null || fail "new expired"
RC=0
"$BIN" verify "$TMP/expired.vcf" > /dev/null 2> "$TMP/exp.err" || RC=$?
[ "$RC" -eq 1 ] || fail "expired verify exit $RC, want 1"
grep -q 'expired' "$TMP/exp.err" || fail "expired message: $(cat "$TMP/exp.err")"
RC=0
"$BIN" new --name "Bad" --id bad --expires "tomorrow" -o "$TMP/bad-exp.vcf" > /dev/null 2> "$TMP/bad-exp.err" || RC=$?
[ "$RC" -eq 2 ] || fail "invalid --expires exit $RC, want 2"
grep -q 'ISO 8601' "$TMP/bad-exp.err" || fail "invalid --expires message: $(cat "$TMP/bad-exp.err")"

echo "[8] revoked card is rejected (exit 1, message says revoked)"
sed '/^X-AGENT-CHECKSUM:/i X-AGENT-REVOKED:2027-01-05T10:00:00Z key compromise' "$TMP/ans.vcf" > "$TMP/revoked.vcf"
"$BIN" sign "$TMP/revoked.vcf" > /dev/null || fail "sign revoked card"
RC=0
"$BIN" verify "$TMP/revoked.vcf" > /dev/null 2> "$TMP/rev.err" || RC=$?
[ "$RC" -eq 1 ] || fail "revoked verify exit $RC, want 1"
grep -q 'revoked' "$TMP/rev.err" || fail "revoked message: $(cat "$TMP/rev.err")"

echo "[9] legacy 0.2.0 cards in passports/ still verify"
for f in passports/*.vcf; do
  "$BIN" verify "$f" 2>/dev/null | grep -q '^ok: ' || fail "legacy passport failed: $f"
done

echo "[10] long ANS field values fold at 75 octets and verify"
LONGHOST="node123456789.node123456789.node123456789.node123456789.node123456789.example.com"
"$BIN" new --name "Long ANS" --id long-ans --ans "ans://v1.0.0.${LONGHOST}" \
  --domain "${LONGHOST}" --expires "2099-01-01" -o "$TMP/long.vcf" > /dev/null || fail "new long ANS"
grep -q '^ ' "$TMP/long.vcf" || fail "long ANS fields were not folded"
awk 'length($0) > 75 { bad=1 } END { exit bad }' "$TMP/long.vcf" || fail "folded ANS line longer than 75 octets"
"$BIN" verify "$TMP/long.vcf" 2>/dev/null | grep -q '^ok: Long ANS' || fail "verify long ANS"
"$BIN" show "$TMP/long.vcf" | grep -q "X-AGENT-ANS: ans://v1.0.0.${LONGHOST}" || fail "unfolded long ANS in show"

echo "[11] industrial example matches the README command and verifies"
if [ -f examples/plc-service-agent.vcf ]; then
  "$BIN" new --name "PLC Service Agent" --id plc-service --role "PLC diagnostics agent" \
    --org "Plant 7 / OT service" --caps "modbus-read,diagnostics" \
    --endpoint "redoubt://plant-7/unit-1" \
    --ans "ans://v1.0.0.plc-service.example.com" --domain "example.com" \
    --expires "2028-01-08" \
    --note "Read-only diagnostics passport for PLC unit 1. Writes to the controller require a Redoubt/1 policy and dual control, not this passport." \
    -o "$TMP/plc.vcf" > /dev/null || fail "new industrial example"
  cmp -s "$TMP/plc.vcf" examples/plc-service-agent.vcf || fail "examples/plc-service-agent.vcf differs from README command output"
  "$BIN" verify examples/plc-service-agent.vcf 2>/dev/null | grep -q '^ok: PLC Service Agent' || fail "verify industrial example"
else
  fail "examples/plc-service-agent.vcf is missing"
fi

echo "SMOKE OK (apass: new, show, json, verify, tamper detection, sign, folding, errors, ANS fields, expiry, revocation, legacy passports, industrial example)"

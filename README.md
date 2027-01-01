<p align="center"><img src="docs/icon.svg" width="88" height="88" alt="apass icon"></p>

<p align="center"><img src="docs/banner.svg" alt="apass" width="100%"></p>

<p align="center"><img src="docs/badge-blood.svg" alt="Blood 0.0.28"> <img src="docs/badge-version.svg" alt="version 0.3.0"> <img src="docs/badge-license.svg" alt="MIT"> <img src="docs/badge-deps.svg" alt="std only"> <img src="docs/badge-tests.svg" alt="20 tests passing"></p>

# apass

**Agent passport: vCard 4.0-compatible identity cards for AI agents, written in Blood — zero dependencies.**

`apass` creates, reads and verifies agent identity cards that any vCard reader understands, with `X-AGENT-*` extensions for the things an agent actually needs to declare: profile, tools, capabilities, endpoint, model, ANS name, domain, expiry, revocation, notes. A built-in **FNV-1a 64 integrity checksum** catches accidental edits (it is not a cryptographic signature). Long values are folded at 75 octets per the vCard spec.

## Relation to ANS

A card is a **portable carrier of identity claims** — a plain vCard 4.0 file any tool can read; **ANS** (Agent Name Service) is the **trusted anchor** — a domain, a registry, a transparency log and a Trust Index that make claims verifiable. The optional fields `X-AGENT-ANS`, `X-AGENT-DOMAIN`, `X-AGENT-EXPIRES` and `X-AGENT-REVOKED` let a card carry its ANS context, but they are unvalidated strings checked locally only: `apass verify` rejects expired cards and cards marked revoked, and always warns that the checksum is integrity, not authentication unless a signature is present. The field mapping, open questions (binding a card to an ANS name, expiry/revocation for a file passport, identity vs authorization with Redoubt/1) and honest limits are in **[docs/ans.md](docs/ans.md)**.

## Demo

<p align="center"><img src="docs/demo.svg" alt="apass terminal demo" width="100%"></p>

<p align="center"><img src="docs/flow.svg" alt="apass pipeline" width="100%"></p>

## Build and run

```sh
blood check .
blood test
blood build apass.main -o target/apass
BIN=./target/apass scripts/smoke.sh

apass new --name N [--id ID] [--role R] [--org O] [--profile P] [--tools a,b]
          [--caps fs,net] [--endpoint E] [--model M] [--ans NAME] [--domain D]
          [--expires ISO8601] [--note S] -o FILE
apass show FILE
apass verify FILE
apass sign FILE
apass json FILE
apass help | --version
```

`--expires` takes an ISO 8601 UTC date (`YYYY-MM-DD`, valid through that UTC day) or instant (`YYYY-MM-DDTHH:MM:SSZ`). `X-AGENT-REVOKED` is an optional free-text field (date/reason) added to a card and re-signed with `apass sign`; `apass verify` rejects it.

### Card format

```
BEGIN:VCARD
VERSION:4.0
FN:PLC Service Agent
UID:urn:agent:plc-service
TITLE:PLC diagnostics agent
ORG:Plant 7 / OT service
X-AGENT-CAPS:modbus-read,diagnostics
X-AGENT-ENDPOINT:redoubt://plant-7/unit-1
X-AGENT-ANS:ans://v1.0.0.plc-service.example.com
X-AGENT-DOMAIN:example.com
X-AGENT-EXPIRES:2028-01-08
X-AGENT-NOTE:Read-only diagnostics passport for PLC unit 1. Writes to the c
 ontroller require a Redoubt/1 policy and dual control, not this passport.
X-AGENT-CHECKSUM:FNV1A64:33fc58aeb3aeb247
END:VCARD
```

### Industrial example: PLC service agent

`examples/plc-service-agent.vcf` is produced and verified by exactly these commands:

```sh
apass new --name "PLC Service Agent" --id plc-service --role "PLC diagnostics agent" \
  --org "Plant 7 / OT service" --caps "modbus-read,diagnostics" \
  --endpoint "redoubt://plant-7/unit-1" \
  --ans "ans://v1.0.0.plc-service.example.com" --domain "example.com" \
  --expires "2028-01-08" \
  --note "Read-only diagnostics passport for PLC unit 1. Writes to the controller require a Redoubt/1 policy and dual control, not this passport." \
  -o examples/plc-service-agent.vcf
apass verify examples/plc-service-agent.vcf
```

The card declares read-only capabilities (`modbus-read,diagnostics`) and no write capability. **Writing to the controller requires a separate Redoubt/1 policy (deny-overrides rules + dual control), not a passport** — the card answers "who is this agent", not "may this operation reach the PLC".

### Real output

```sh
$ apass new --name "Forgessa" --id forgessa --role "App Builder" \
    --tools "bsvg,agent-sidecar,bgraph" --caps "fs,net,proc" -o forgessa.vcf
wrote forgessa.vcf (441 bytes, checksum 0f4c2a9b7e1d3a55)

$ apass show examples/plc-service-agent.vcf
FN: PLC Service Agent
UID: urn:agent:plc-service
TITLE: PLC diagnostics agent
ORG: Plant 7 / OT service
X-AGENT-CAPS: modbus-read,diagnostics
X-AGENT-ENDPOINT: redoubt://plant-7/unit-1
X-AGENT-ANS: ans://v1.0.0.plc-service.example.com
X-AGENT-DOMAIN: example.com
X-AGENT-EXPIRES: 2028-01-08
X-AGENT-NOTE: Read-only diagnostics passport for PLC unit 1. Writes to the controller require a Redoubt/1 policy and dual control, not this passport.
X-AGENT-CHECKSUM: FNV1A64:33fc58aeb3aeb247

$ apass verify examples/plc-service-agent.vcf
note: X-AGENT-CHECKSUM is an FNV-1a integrity checksum, not authentication — this card is unsigned (no X-AGENT-SIGNATURE)
ok: PLC Service Agent (urn:agent:plc-service), checksum valid

$ apass verify expired.vcf; echo "exit=$?"
apass: verification failed (1 problems):
expired: X-AGENT-EXPIRES 2020-01-01 is in the past
exit=1

$ apass verify revoked.vcf; echo "exit=$?"
apass: verification failed (1 problems):
revoked: card carries X-AGENT-REVOKED: 2027-01-05T10:00:00Z key compromise
exit=1

$ apass json examples/plc-service-agent.vcf
{"FN":"PLC Service Agent","UID":"urn:agent:plc-service","TITLE":"PLC diagnostics agent","ORG":"Plant 7 / OT service","X-AGENT-CAPS":"modbus-read,diagnostics","X-AGENT-ENDPOINT":"redoubt://plant-7/unit-1","X-AGENT-ANS":"ans://v1.0.0.plc-service.example.com","X-AGENT-DOMAIN":"example.com","X-AGENT-EXPIRES":"2028-01-08",...,"checksum":"33fc58aeb3aeb247"}
```

The `note:` line is written to stderr; stdout stays `ok: ...` so scripts can keep piping it.

## How it works

```
apass (one binary, std only)
  ├─ parse_card()   unfold continuation lines, strip group prefixes, parse KEY:VALUE, require BEGIN/END
  ├─ serialize()    BEGIN/END, VERSION:4.0, folded properties, fresh checksum
  ├─ fold_line()    fold at 75 octets on UTF-8 boundaries (continuation starts with one space)
  ├─ checksum()     FNV-1a 64 (wrapping) over canonical lines -> 16 hex digits via std.enc.push_hex
  ├─ parse_expires() ISO 8601 UTC expiry -> Unix seconds (date-only valid through the UTC day)
  ├─ verify_card()  VERSION 4.0, FN present, UID starts with urn:agent:, checksum, EXPIRES format, REVOKED
  ├─ verify_card_at() verify_card + wall-clock expiry check (verify_card stays clock-free)
  └─ show/json/sign/new
```

## Limits and boundaries

- The checksum is **integrity, not authentication**: FNV-1a 64 detects accidental edits and naive tampering, anyone can recompute it. **Ed25519/signatures are not implemented** — Blood's crypto libraries are unaudited and not for production, so signing stays on the plan instead of shipping unaudited crypto for a checkbox. `apass verify` warns about this for every unsigned card.
- `X-AGENT-ANS` and `X-AGENT-DOMAIN` are strings, not verified against any registry or DNS record. `X-AGENT-EXPIRES` is checked against the local clock; `X-AGENT-REVOKED` is a local marker — neither consults a network service. See [docs/ans.md](docs/ans.md).
- Minimal vCard support: flat properties only (`KEY:VALUE`), no parameters (`;TYPE=...` is kept inside the value), no quoted-printable, no `N` structured fields parsing, no multiple cards per file.
- Folding counts UTF-8 octets; continuation lines start with one space (spec allows space or tab; parsing accepts both).
- 20 unit tests (`blood test`) + `scripts/smoke.sh` (11 stages: new, folding ≤75 octets, show, json, verify, tamper detection, sign, error paths, ANS fields round-trip, expiry, revocation, legacy passports, industrial example).

## Provenance

Built for the Blood toolbox of this workspace: agents (libraressa, archivessa, chartessa, forgessa) need a portable, human- and machine-readable identity card — a vCard 4.0 with agent extensions, generated by a zero-dependency Blood binary. 0.3.0 adds optional ANS fields and the [docs/ans.md](docs/ans.md) position paper for the ANS Community Kickoff.

## License

MIT — see [LICENSE](LICENSE).

## Passports for the whole team (v0.2.0)

`scripts/mkpassports.sh ./target/apass passports` issues and verifies cards for every agent:

| card | role | tools | endpoint |
|---|---|---|---|
| `passports/forgessa.vcf` | App Builder | bsvg, bloom, bfm, bedit, bsed, bawk, agent-sidecar | unix:/run/tadd.sock |
| `passports/libraressa.vcf` | Information search | bweb, blood-browser | cdp:127.0.0.1:9222 |
| `passports/archivessa.vcf` | Archive keeper | bmuse, bjq, bsvg | lost-tech-museum |
| `passports/chartessa.vcf` | Showcase and stacks | bsvg, bscreen | museum/stacks |
| `passports/careeressa.vcf` | Job search | bmail, jobtrack, cdigest | careeressa workspace |

All five 0.2.0 cards still verify unchanged under 0.3.0 (`scripts/smoke.sh` checks them on every run).

### Two folding bugs fixed by issuing real cards

1. `parse_card` unfolded continuation lines with `trim_start`, which ate the note's own leading space
   (`" smokes"` → `"smokes"`) and broke the checksum.
2. Non-continuation lines were `trim`-ed, so a note whose fold boundary landed on a space lost that
   space too (`"finds and "` + `"provenance."` → `"finds andprovenance."`).

Both are regression-tested (`long note survives folding: spaces at the fold boundary are kept`), and every issued card passes `apass verify`.

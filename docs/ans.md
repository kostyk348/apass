# apass and the Agent Name Service (ANS)

**Short version:** a card is a *portable carrier of identity claims* — a plain vCard 4.0 file any tool can read. ANS is the *trusted anchor* — a domain, a registry, a transparency log and a Trust Index that make those claims verifiable. A card does not prove an agent owns a domain; ANS does.

## What each side is

**apass** is a zero-dependency Blood binary that creates, reads and verifies agent identity cards: standard vCard 4.0 (`BEGIN:VCARD` / `VERSION:4.0` / `FN` / `UID` / `END:VCARD`) plus `X-AGENT-*` extensions for profile, tools, capabilities, endpoint, model, ANS name, domain, expiry, revocation and notes, with an FNV-1a 64 checksum over the canonical lines. It works offline and its output opens in any vCard reader (contacts apps, phone address books, generic parsers).

**ANS** (Agent Name Service, Linux Foundation project, based on `draft-narajala-courtney-ansv2`) anchors agent identity to a DNS domain. A Registration Authority verifies domain control (DNS/ACME), issues certificates bound to a versioned ANS name such as `ans://v1.0.0.plc-service.example.com`, and seals lifecycle events into an append-only transparency log (SCITT/COSE receipts). The companion Trust Index scores registered agents on five dimensions — integrity, identity, solvency, behavior, safety — and returns signed evaluations. Assurance tiers (Bronze/Silver/Gold) let a relying party pick the level a transaction needs.

## Field mapping

| apass card field | What the card says | Closest ANS concept | Trust level |
|---|---|---|---|
| `FN`, `UID` | display name, local handle `urn:agent:<id>` | agent name / ANSName (but unversioned, unverified) | self-asserted |
| `X-AGENT-ANS` | the agent's claimed ANS name, verbatim | ANSName URI `ans://v<version>.<domain>` | claim until checked against the registry |
| `X-AGENT-DOMAIN` | owner/operator domain | the identity anchor: domain whose control the RA verified | claim until checked against the registry |
| `X-AGENT-EXPIRES` | card expiry, ISO 8601 UTC | certificate validity / registration expiry | locally checkable, self-asserted |
| `X-AGENT-REVOKED` | optional free-text revocation marker (date/reason) | revocation lifecycle event in the transparency log | self-asserted, no network lookup |
| `X-AGENT-CAPS`, `TOOLS`, `ENDPOINT`, `MODEL`, `PROFILE` | declared capabilities and reachability | agent metadata / Trust Index inputs at most | self-asserted; never authorization |
| `X-AGENT-CHECKSUM` | FNV-1a 64 over canonical lines | *no ANS equivalent* — ANS integrity comes from CA-issued certificates and transparency-log receipts | integrity only, not authentication |
| `X-AGENT-NOTE` | free-text description | none | self-asserted |

## What apass contributes to an ANS use case

- A human- and machine-readable **profile companion** to an ANS registration: what the agent is for, who operates it, where it listens, which domain and ANS name it claims, when the card expires.
- **Offline handoff**: vCards travel through contact lists, tickets, USB sticks and chat attachments where a registry client is not available. The card is readable by generic tools; the ANS check happens separately and authoritatively.
- **A clean separation of concerns**: the card never pretends to be a credential. `apass verify` checks structure, checksum and local expiry/revocation fields, and always warns that the checksum is integrity, not authentication.

## Industrial example: PLC service agent

`examples/plc-service-agent.vcf` is issued by the command in the README:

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

The card declares read-only capabilities (`modbus-read,diagnostics`) and nothing else. **Writing to the controller requires a separate authorization policy — Redoubt/1 (deny-overrides policy over function/address/role plus dual control) — not a passport.** A passport answers "who is this agent"; Redoubt answers "may this operation reach the PLC right now".

## Open questions

1. **Binding a card to an ANS name.** `X-AGENT-ANS` is a string; nothing ties it to `X-AGENT-DOMAIN` or to the specific file. Options to explore: recording a hash of the card (or its contact block) in an ANS-registered metadata field / transparency-log statement; hosting the card at a well-known URL under the verified domain; signing the card with a key attested by the ANS identity certificate. Today none of these is implemented, so a consumer must resolve the ANS name through its registry and compare the claimed fields, not trust the card.
2. **Expiry and revocation for a file passport.** `X-AGENT-EXPIRES` is checked locally against the wall clock (an expired card makes `apass verify` fail with exit 1). `X-AGENT-REVOKED` is likewise a local field: it rejects a card that carries the marker, but an offline copy can be stale forever, and anyone can edit or re-sign it with `apass sign`. Real revocation must come from the ANS transparency log or a registry status endpoint, not from the file.
3. **Identity vs authorization.** Identity (card + ANS) says who an agent is and which domain stands behind it. Authorization says what it may do to a resource. Capabilities on the card are declarations, not permissions: a card listing `modbus-read` does not grant even a read, and a card can never grant a PLC write. The Redoubt/1 example above is the boundary: identity documents belong to the agent, policy decisions belong to the resource owner's gate.
4. **Signatures.** Ed25519 is not implemented. Blood's crypto libraries (`std.crypto`, `std.hash`, TLS packages) are explicitly unaudited and not for production; shipping unaudited crypto just to tick a box would weaken the story, not strengthen it. A real signature (Ed25519/COSE, key attested by an ANS identity credential) stays on the plan until audited tooling is available.

## Honest limits

- `X-AGENT-CHECKSUM` is **FNV-1a 64 integrity, not authentication**: anyone can recompute it. `apass verify` says so on stderr for every unsigned card.
- `X-AGENT-ANS` and `X-AGENT-DOMAIN` are **not validated** against any registry or DNS record. They are claims for a verifier to check.
- Expiry is checked locally; revocation is only a marker in the file; neither talks to the network.
- The card format is vCard 4.0-compatible for flat properties (`KEY:VALUE`, 75-octet folding); it has no parameters, no quoted-printable, no structured `N` parsing and one card per file.
- None of this makes apass an ANS implementation: it has no registry, transparency-log client, certificate handling or Trust Index integration.

## Links

- ANS specification and reference implementation: <https://github.com/agentnameservice>
- ANS v2 Internet-Draft: `draft-narajala-courtney-ansv2`
- Trust Index specification: <https://github.com/agentnameservice/trust-index-spec>
- Redoubt/1 (PLC control channel): <https://github.com/kostyk348/redoubt>

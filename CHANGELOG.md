# Release notes — apass 0.3.0

**ANS-readiness release (1 January 2027).** The card format is backwards compatible: all 0.1.0/0.2.0 cards, including every card in `passports/`, still verify with `apass verify`.

## Added

- **Optional ANS fields** in the card format:
  - `X-AGENT-ANS` — claimed ANS name (verbatim string; no registry validation);
  - `X-AGENT-DOMAIN` — owner/operator domain;
  - `X-AGENT-EXPIRES` — card expiry, ISO 8601 UTC (`YYYY-MM-DD`, valid through that UTC day, or `YYYY-MM-DDTHH:MM:SS[.frac]Z`);
  - `X-AGENT-REVOKED` — optional free-text revocation marker (date/reason), file-local only.
- **CLI**: `apass new --ans NAME --domain DOMAIN --expires ISO8601`; `apass show` and `apass json` print the new fields when present.
- **Verification**:
  - an expired card (`X-AGENT-EXPIRES` in the past) fails with exit 1 and an `expired:` message;
  - a card carrying `X-AGENT-REVOKED` fails with exit 1 and a `revoked:` message;
  - a malformed `X-AGENT-EXPIRES` is rejected;
  - every unsigned card prints a warning on stderr that the checksum is integrity, not authentication.
- **Docs**: `docs/ans.md` — how apass relates to the Agent Name Service (field mapping, open questions, limits); README section "Relation to ANS"; industrial example `examples/plc-service-agent.vcf` (PLC diagnostics agent, read-only capabilities, Redoubt/1 boundary note).
- **Tests**: 7 new unit tests (20 total) covering ANS field round-trip, expiry parsing, expired/revoked rejection, folding of long ANS values and legacy 0.2.0 cards; smoke script extended to 11 stages including the industrial example.

## Compatibility

- Existing card format and field order unchanged; new fields are optional and only emitted when requested.
- `apass verify` stdout for a valid card is unchanged (`ok: <FN> (<UID>), checksum valid`); the integrity-not-authentication note goes to stderr.
- Legacy `passports/*.vcf` verify unchanged.

## Known limitations

- FNV-1a 64 is an integrity checksum, **not a signature**; Ed25519 is not implemented.
- Blood crypto libraries are unaudited, so signing is deliberately not shipped yet.
- `X-AGENT-ANS` / `X-AGENT-DOMAIN` are strings only: no registry, DNS or transparency-log lookups.
- Expiry is checked against the local clock; revocation is a local field and does not consult a revocation service.
- See `docs/ans.md` for the identity-vs-authorization boundary and open questions.

# UI rules — rule IDs

**Rule wording** lives in `specs/domain-*.md`, `specs/business-rules.md`, and feature specs.  
**UI chrome / area rebuild** lives under [`docs/ux-redesign/`](../ux-redesign/README.md).

The former product-map hub, Draw.io companion, and inventory projection pipeline are **retired**.

| Need | Go to |
|------|--------|
| Domain / acceptance IDs | `specs/domain-business-rules.md`, `domain-acceptance-criteria.md`, `business-rules.md` |
| UI area briefs & shots | [`../ux-redesign/`](../ux-redesign/README.md) |
| Screenshot / journey notes | [`../atlas/README.md`](../atlas/README.md) |

## Rule ID forms

| Form | Example | Source |
|------|---------|--------|
| Domain AC | `DAC-P1-007` | `domain-acceptance-criteria.md` |
| Domain BR | `DBR-EQP-001` | `domain-business-rules.md` |
| Feature BR | `BR-BLD-008` | `business-rules.md` |
| Slice SC | `001:SC-001` | feature `spec.md` |
| Slice acceptance scenario | `002:US1-AS2` | user story scenarios |

Ranges like `DBR-EQP-001–008` expand when docs or tools generate labels.

## Scope

- **In:** production Flutter/Jaspr surfaces, signed-in/out variants, P1/P2 flows, shared pickers.
- **Out:** operator verification is Flutter-only ([`DEBUG.md`](../../DEBUG.md)).

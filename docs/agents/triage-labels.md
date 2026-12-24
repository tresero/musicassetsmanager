# Triage Labels

The skills speak in terms of five canonical triage roles. This file maps those roles to the actual label strings used in this repo's issue tracker.

| Label in mattpocock/skills | Label in our tracker | Meaning                                  |
| -------------------------- | -------------------- | ---------------------------------------- |
| `needs-triage`             | `needs-triage`       | Maintainer needs to evaluate this issue  |
| `needs-info`               | `needs-info`         | Waiting on reporter for more information |
| `ready-for-agent`          | `ready-for-agent`    | Fully specified, ready for an AFK agent  |
| `ready-for-human`          | `ready-for-human`    | Requires human implementation            |
| `wontfix`                  | `wontfix`            | Will not be actioned                     |

When a skill mentions a role (e.g. "apply the AFK-ready triage label"), use the corresponding label string from this table.

Edit the "Label in our tracker" column to match whatever vocabulary you actually use.

## Type labels

Every open issue also carries one type label:

| Label | Use for |
| --- | --- |
| `bug` | Something isn't working |
| `feature` | A planned feature, specified enough to build |
| `report` | A report or a fixed check |
| `wishlist` | An idea to think about; not specified or committed |
| `tests` | Test suite and manual checks, not a feature |
| `documentation` | Docs only |
| `accessibility` | A barrier for people with disabilities |

## Revision History

| Date | Revision |
|---|---|
| 2026-10-08 | Initial version |
| 2026-12-24 | Type labels; `enhancement` renamed `feature` |

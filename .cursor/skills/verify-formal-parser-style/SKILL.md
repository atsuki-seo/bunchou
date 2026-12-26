---
name: verify-formal-parser-style
description: Formally exercise the Parser rule that every manuscript must declare style before body text, using Swift Testing on real Parser.parse. Run after Parser.swift or preamble validation changes.
---

# Formal verify: Parser style required

**Property (plain language):** If the preamble ends without assigning `style`, `Parser.parse` must throw `ParseError` and must not return a `Manuscript`. **Harm if broken:** Bunchou would typeset with an undefined house style, producing wrong page specs and silently wrong output.

**Tool:** Swift Testing against the real `BunchouCore.Parser` implementation (not a hand-written model). Swift has no in-repo SMT verifier; bounded generation (`300` random preambles per run) exercises the actual throw path in `Parser.swift`.

## Coverage

| Code | Role |
|------|------|
| `Sources/BunchouCore/Parser.swift` | Preamble loop; `setup.style.isEmpty` → `ParseError.message("style がない")` |
| `Tests/BunchouCoreTests/FormalParserStyleTests.swift` | `formalParserRejectsMissingStyle`, `formalParserAcceptsMinimalJournalWithStyle` |

**Sync commit:** Re-read this block at the start of every run. Update the hash only after you confirm the tests still describe the code at HEAD.

`last_verified_commit`: `1976d7b8ca39cba69b68a8198ddbaf93beef01b6`

If `git merge-base --is-ancestor last_verified_commit HEAD` is false, or `Parser.swift` changed since that commit, re-run the check and reconcile before trusting a pass.

## Run

```bash
tools/formal/run_parser_style.sh
```

Requires Swift 6.x with Testing library (same as `swift test`). Exit `0` means both formal tests passed.

Filter:

```bash
swift test --filter FormalParserStyle
```

## Interpret results

- **Failure on `formalParserRejectsMissingStyle`:** A manuscript without `style` parsed successfully — treat as a product bug unless the test generator included `style:` (test bug).
- **Failure on accept test:** Minimal journal preamble no longer parses — either intentional schema change (update tests and sync commit) or regression.

**Able to fail:** Disabling the `setup.style.isEmpty` throw in `Parser.swift` makes `formalParserRejectsMissingStyle` fail (300 expectation failures). Do not weaken the test to match.

## Modeling limits

- Verifies only the **style presence** gate, not valid style names, font-size rules, or body parsing.
- Random preambles use safe keys (`title`, `author`, `abstract`, `keywords`, `columns`) so failures implicate the style gate, not `font-size` validation.
- Does not prove behavior of the `bunchou` CLI wrapper unless `Parser.parse` is what the CLI calls (it is).

## After intentional Parser changes

1. Update `FormalParserStyleTests.swift` if preamble rules changed on purpose.
2. Run `tools/formal/run_parser_style.sh`.
3. Set `last_verified_commit` in this file to `git rev-parse HEAD`.

## Maintenance

Use `/maintain-formal-verification-skill` when this skill drifted without a re-run.

**Related:** End-to-end CLI proof for the same rule is in `verify-bunchou` → `features/style-required.md`.
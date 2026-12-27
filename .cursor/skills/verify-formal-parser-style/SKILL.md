---
name: verify-formal-parser-style
description: Formally exercise style resolution after parse — optional style in preamble, required after StyleResolution.resolve. Run after Parser.swift, StyleBundle.swift, or preamble validation changes.
---

# Formal verify: style resolution

**Property (plain language):** `Parser.parse` may leave `style` empty. `StyleResolution.resolve` must throw when manuscript, CLI, and `bunchou.toml` all fail to supply a style. Priority: manuscript `style:` > `--style` > `bunchou.toml` > error. **Harm if broken:** Bunchou would typeset with an undefined document class.

**Tool:** Swift Testing against `BunchouCore.Parser` and `StyleResolution` (`300` random preambles without `style` per run).

## Coverage

| Code | Role |
|------|------|
| `Sources/BunchouCore/Parser.swift` | Preamble; style optional at parse |
| `Sources/BunchouCore/StyleBundle.swift` | `StyleResolution.resolve`, aliases, bundles |
| `Tests/BunchouCoreTests/FormalParserStyleTests.swift` | `formalParserAllowsMissingStyleBeforeResolve`, `formalResolveRejectsMissingStyle`, `formalResolveAcceptsMinimalJournalWithStyle` |

## Run

```bash
tools/formal/run_parser_style.sh
```

## Interpret results

- **Failure on `formalResolveRejectsMissingStyle`:** Resolve accepted a manuscript with no style source — product bug.
- **Failure on `formalParserAllowsMissingStyleBeforeResolve`:** Parse throws on missing style — revert to optional parse or update tests intentionally.

**Related:** CLI end-to-end proof in `verify-bunchou` → `features/style-required.md`.
---
name: verify-formal-parser-style
description: Formally exercise style resolution after parse — optional style in preamble, UA default after StyleResolution.resolve when no source is set. Run after Parser.swift, StyleBundle.swift, or preamble validation changes.
---

# Formal verify: style resolution

**Property (plain language):** `Parser.parse` may leave `style` empty. `StyleResolution.resolve` applies the UA default (`article` tokens) when manuscript, CLI, and `bunchou.toml` all omit a style, and leaves `ms.setup.style` empty. Priority: manuscript `style:` > `--style` > `bunchou.toml` > UA default. Unknown names still error. **Harm if broken:** Bunchou would typeset with wrong geometry or accept undefined class names.

**Tool:** Swift Testing against `BunchouCore.Parser` and `StyleResolution` (`300` random preambles without `style` per run).

## Coverage

| Code | Role |
|------|------|
| `Sources/BunchouCore/Parser.swift` | Preamble; style optional at parse |
| `Sources/BunchouCore/StyleBundle.swift` | `StyleResolution.resolve`, bundles, UA default |
| `Tests/BunchouCoreTests/FormalParserStyleTests.swift` | `formalParserAllowsMissingStyleBeforeResolve`, `formalResolveAppliesUADefaultWhenStyleOmitted`, `formalResolveAcceptsMinimalArticle2colTightWithStyle` |

## Run

```bash
tools/formal/run_parser_style.sh
```

## Interpret results

- **Failure on `formalResolveAppliesUADefaultWhenStyleOmitted`:** Resolve did not apply UA margins or threw without a style source — product bug.
- **Failure on `formalParserAllowsMissingStyleBeforeResolve`:** Parse throws on missing style — revert to optional parse or update tests intentionally.

**Related:** CLI end-to-end proof in `verify-bunchou` → `features/style-ua-default.md`.
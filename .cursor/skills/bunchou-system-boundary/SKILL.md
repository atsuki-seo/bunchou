---
name: bunchou-system-boundary
description: >-
  Answer Bunchou product positioning and scope using a fixed four-layer system
  boundary (product definition, engine APIs, reference profiles, platform
  closure). Use only when the user explicitly invokes this skill by name,
  slash command, or manual attachment — not from ambient questions alone.
disable-model-invocation: true
---

# Bunchou system boundary

Explain **where Bunchou stops and what it officially promises**, without mixing layers. Ground answers in the current repository (read paths below when facts are uncertain).

## Audience language

Write all explanatory prose in **the same language as the user’s messages** in the active chat (identifiers, paths, matrix IDs, and CLI commands stay as in the repo). If the user mixes languages, follow the language they use for the question.

## Invocation

Load this skill only by **manual attachment** or by naming `bunchou-system-boundary` in the user message (e.g.「bunchou-system-boundary スキルで」「@bunchou-system-boundary」). `disable-model-invocation` is set. ambient questions must not pull it in.

Default user prompt when they only say “run the skill”:

```text
bunchou-system-boundary スキルを使い、いまの main における Bunchou の system boundary を4層レポートで答えてほしい。
実装・ドキュメント追加・コミットはしない（説明のみ）。（フレームは本 SKILL の Mandatory question frame）
```

## When this skill runs

The user explicitly attached or named this skill. Do not substitute a one-line product pitch; produce the **four-layer report** (or answer a sub-question by mapping it to one layer first).

## Investigation order

1. [README.md](README.md) — product tagline (“manuscript in, PDF out”).
2. [docs/house-style-platform-plan.md](docs/house-style-platform-plan.md) — platform vs reference profiles, exit-check.
3. [docs/page-band-spec.md](docs/page-band-spec.md) — **Implementation status** (page bands, folio, runningMark, trim boxes).
4. [docs/house-style-matrix.md](docs/house-style-matrix.md) — row **Stage** (投稿用 vs 最終原稿), **Verdict**, J17 vs T4.
5. [docs/house-style-execution-plan.json](docs/house-style-execution-plan.json) — `platform_closure_ids`, `out_of_scope_ids` (e.g. J17).
6. [docs/document-class-spec.md](docs/document-class-spec.md) — document class JSON vs engine; `pageStyle`, `contract`.
7. Optional smoke: `examples/styles/`, `tools/run_house_style_smoke.sh`; gate: `./tools/house_style_execution_ctl.sh status` (no need to run full exit-check unless the user asks for live proof).

Society-specific rules belong in **data** (`examples/styles/*.json`, matrix rows), not Swift branches — verify with `docs/house-style-platform-plan.md` if challenged.

## Mandatory question frame

If the user did not specify a frame, apply this verbatim structure to organize the answer (headings may be translated to the user’s language; keep layer separation):

```text
Bunchou の system boundary を、次の4層で答えてほしい（混ぜない）:
1) 対外の製品定義（パイプラインか執筆ツールか）
2) layout engine が既に持つ汎用 API（page band / trim / folio 等）
3) リポジトリが公式に持つ reference publication profile（examples/styles + smoke）
4) platform closure が保証する house-style 行（submission / final どちらの Stage か）

特に「最終刊行・ランニング・ページ番号」は、(2)の実装有無と (3)(4)の登録・検収有無を分けて答えて。
学会向けを Swift に持つ必要があるかは最後に一行で。
```

(Never use 页码; use ページ番号 in Japanese.)

## Output template

Use this shape (translate section titles for the user’s language):

```markdown
## 1. 対外の製品定義
[Typesetting pipeline vs authoring tool; cite README / platform plan.]

## 2. Layout engine（汎用 API）
[What exists in BunchouCore/BunchouPDF: page bands, trim submission/final, folio slot source, runningMark, PageBoxSet — cite page-band-spec Implementation status and code only if needed.]

## 3. Reference publication profiles
[Which `examples/styles/*.json` and repr `.bch` are official smoke targets; what is not shipped as a reference profile.]

## 4. Platform closure
[What `house_style_execution_ctl.sh exit-check` ANDs; which matrix Stages and IDs are in `platform_closure_ids` vs `out_of_scope_ids`; mention EXIT_MET only if verified this session.]

### 最終刊行・ランニング・ページ番号
| 観点 | (2) エンジン | (3) 公式プロファイル | (4) 検収 |
| --- | --- | --- | --- |
| … | … | … | … |

**学会向け Swift 分岐:** [一行 — 通常「不要; JSON + matrix + band literals」]
```

## Layer rules (do not blend)

| Layer | Answers | Does not answer |
| --- | --- | --- |
| 1 | User-visible promise, in/out of product | Matrix row IDs alone |
| 2 | Capability whether or not IPSJ uses it | “公式サポート” |
| 3 | What the repo tests and documents as reference | Every possible society |
| 4 | What must be green for platform closure | Future backlog the user did not ask to implement |

**Intentional skip** (`out_of_scope_ids`, matrix 対象外): not the same as “engine missing”. Say which.

**Submission vs final:** T4 (no page numbers) is submission; J17 (final trim, running head, page number) is typically out of closure — separate rows.

## Short invocations

If the user only asks one slice, answer that layer first, then one sentence on how it relates to the other three. Still end with the one-line Swift verdict if the question touched societies or 最終刊行.

## Examples

**User:** 「論文組版パイプラインになった？」  
→ Layer 1 + 4: pipeline definition; closure gate; not a writing app.

**User:** 「最終刊行は未実装？」  
→ Split table: (2) shipped APIs vs (3)(4) J17 not in official closure.

**User:** 「学会向けをコードに書く必要ある？」  
→ Layer 2–3 + final one-liner; cite platform plan “not in hard-coded Swift branches”.
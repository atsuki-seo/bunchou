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

## Audience language（ユーザー向けの言語）

The **delivered report** is for the human reader, not for the skill file.

| 要素 | 言語 |
| --- | --- |
| 見出し、本文、表のセル説明、一行結論 | **ユーザーがそのターンで使っている言語**（日本語が多い想定） |
| リポジトリの識別子 | 原文のまま（`platform_closure_ids`, パス、CLI コマンド、README の英語引用句） |

ユーザーが英語だけで聞いたら見出しと説明は英語にする。構造は下記 **出力テンプレ（日本語・正本）** と同じ 4 層。日本語ユーザーには見出しをそのまま使ってよい。

スキル本体の指示文は英語でも、**出力例は日本語を正本**とする（エージェントが形をコピーしやすくするため）。

## Invocation

Load this skill only by **manual attachment** or by naming `bunchou-system-boundary` in the user message (e.g.「bunchou-system-boundary スキルで」「@bunchou-system-boundary」). `disable-model-invocation` is set. ambient questions must not pull it in.

Default user prompt when they only say “run the skill”:

```text
bunchou-system-boundary スキルを使い、いまの main における Bunchou の system boundary を、本 SKILL の既定レポート（layers 1・3・4＋拡張点への参照）で答えてほしい。
実装・ドキュメント追加・コミットはしない（説明のみ）。
```

## When this skill runs

The user explicitly attached or named this skill. Do not substitute a one-line product pitch; produce the **default positive report** (layers 1, 3, 4 plus extension-point pointers). Use the full four-layer template including layer 2 engine detail when the user asks how the layout engine works or when they ask about **final publication / official IPSJ conformance**.

## Investigation order

1. [README.md](README.md) — Platform conformance, product tagline.
2. [docs/house-style-platform-plan.md](docs/house-style-platform-plan.md) — Conformance scope, reference profiles, exit-check.
3. [docs/page-band-spec.md](docs/page-band-spec.md) — **Implementation status** (page bands, folio, runningMark, trim boxes).
4. [docs/house-style-execution-plan.json](docs/house-style-execution-plan.json) — `platform_closure_ids`, `exit_gates`, `product_goal.reference_profiles`.
5. [docs/document-class-spec.md](docs/document-class-spec.md) — document class JSON vs engine; `pageStyle`, `contract`.
6. Optional smoke: `examples/styles/`, `tools/run_house_style_smoke.sh`; gate: `./tools/house_style_execution_ctl.sh status` (no need to run full exit-check unless the user asks for live proof).

Read [docs/house-style-matrix.md](docs/house-style-matrix.md) only when the user asks about a specific matrix row, society audit traces, or **official final-journal acceptance**.

Society-specific rules belong in **data** (`examples/styles/*.json`, matrix rows), not Swift branches — verify with `docs/house-style-platform-plan.md` if challenged.

## Mandatory question frame (full four layers)

If the user explicitly requests the four-layer frame or asks about engine APIs vs closure, apply:

```text
Bunchou の system boundary を、次の4層で答えてほしい（混ぜない）:
1) 対外の製品定義（パイプラインか執筆ツールか）
2) layout engine の拡張 API（page band / folio / runningMark / trim 等）
3) リポジトリが公式に持つ reference publication profile（examples/styles + smoke）
4) platform closure が保証する house-style 行（execution plan の platform_closure_ids）

「最終刊行の公式適合」を聞かれたときだけ、監査行列と公式 profile の差を表で示す（本 SKILL の Optional final-publication table）。
```

(Never use 页码; use ページ番号 in Japanese.)

## 出力テンプレ（既定・日本語・正本）

Users who only invoke the skill without a sub-question get **this** shape. Do **not** include the optional final-publication table unless the user asked about official final-journal conformance.

```markdown
## 1. 対外の製品定義

Bunchou は論文執筆アプリではなく、**組版パイプライン**（原稿テキストと document class JSON から PDF を出す）です。README の Platform conformance と `docs/house-style-platform-plan.md` の publishing platform 定義に合わせ、推敲 UI や投稿ポータルは製品の中心に含めません。

## 2. 拡張点（normative spec への参照）

ページ家具・folio・ランニング・trim は `docs/page-band-spec.md` の拡張点として仕様化されています。Implementation status 時点で六スロット帯・folio スロット・`runningMark`・submission/final の PageBoxSet は **Shipped** です。投稿用 reference profile が folio を載せないのは [acceptance.md](docs/acceptance.md) 上のプロファイル設計であり、API 欠落ではありません。

（ユーザーが engine API の詳細を求めたときだけ、同ドキュメントから表やフィールド例を引用して layer 2 を厚くする。）

## 3. Reference publication profiles（公式）

`house-style-execution-plan.json` の `product_goal.reference_profiles` と、`tools/run_house_style_smoke.sh` が typeset する repr／`paper-sample`／layout-fill が公式の参照です（例: `article-2col-tight`, `article-2col-compact`）。バンドル同梱は `article` のみで、その他は `examples/styles/*.json` です。

## 4. Platform closure

`./tools/house_style_execution_ctl.sh exit-check` は `exit_gates`（計画 verify、`swift test`、math verify、reference smoke）の AND です。製品約束の house-style 行は `platform_closure_ids` のみ（`docs/house-style-platform-plan.md` Conformance scope）。`EXIT_MET` はそのセッションで exit-check を回したときだけ書く。

**学会向け Swift 分岐:** 不要。`examples/styles`・行列・`band-*:` に載せ、`house-style-platform-plan.md` どおり Swift 分岐は増やさない。
```

## Optional final-publication table（明示質問時のみ）

Use when the user asks whether **official IPSJ final-journal** (or similar) conformance is promised — not in the default report.

```markdown
### 最終刊行の公式適合（監査 vs 約束）

| 観点 | 拡張 API（page-band-spec） | 公式 reference profile | platform_closure_ids |
| --- | --- | --- | --- |
| ページ番号 | スロット `source: folio` — Shipped | 投稿用は folio なしが前提 | **T4** 適合 |
| ランニング | `runningMark` / `band-*:` — Shipped | プロファイルごとに JSON で足す | 投稿用 closure 行で検収 |
| 最終 trim | `trim: final` / TrimBox — Shipped | 最終誌専用 profile は reference_profiles 外 | 監査行 **J17** は closure 索引外（`house-style-matrix.md` IPSJ published sample 節） |

公式 profile として IPSJ 最終誌を閉じていない旨を一行で述べ、未実装と誤読しないよう「API はある／約束は submission closure＋reference_profiles」と分ける。
```

英語ユーザー向けは見出しを英訳してよい。

## 層の混同禁止（エージェント向け）

| 層 | ユーザーに答えること | 答えないこと |
| --- | --- | --- |
| 1 | 製品として何を約束するか（positive） | 監査行 ID の羅列をデフォルトで出すこと |
| 2 | 仕様書上の拡張能力 | 「学会公式サポート」の宣言 |
| 3 | smoke／文書で公式の profile | ありうる全会誌の網羅 |
| 4 | `platform_closure_ids` と exit-check | `out_of_scope_ids` を must-be や未実装リストとして宣伝すること |

**行列「対象外」** と **エンジン未実装** は別物。対象外は closure 約束に含めないだけで、page-band-spec の Shipped API を否定しない。

## 短い質問への出し方

一部分だけ聞かれたらその層を先に答え、他層との関係を一文足す。学会・最終刊行に触れたら **Optional final-publication table** を使い、学会向け Swift 分岐の一行は省略しない。

## 質問例と出力の切り口（ユーザー向けの言い方）

| ユーザーの質問 | 主に書く層 | ユーザー向けの要点（日本語例） |
| --- | --- | --- |
| 「論文組版パイプラインになった？」 | 1 + 4 | 「執筆ツールではなく原稿→PDF のパイプライン。`platform_closure_ids` と exit-check が約束する範囲まで公式に閉じている。」 |
| 「最終刊行は未実装？」 | 2 + Optional 表 | 「folio・runningMark・trim の API は Shipped。IPSJ 最終誌を公式 reference profile としては検収していない（監査行 J17 は closure 外）。」 |
| 「学会向けをコードに書く必要ある？」 | 2–3 + 一行 | 「Swift 分岐は不要。JSON と `band-*:` で足す設計。」 |
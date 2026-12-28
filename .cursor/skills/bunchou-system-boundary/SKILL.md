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
| リポジトリの識別子 | 原文のまま（`J17`, `platform_closure_ids`, パス、CLI コマンド、README の英語引用句） |

ユーザーが英語だけで聞いたら見出しと説明は英語にする。構造は下記 **出力テンプレ（日本語・正本）** と同じ 4 層＋表＋最終一行。日本語ユーザーには見出しをそのまま使ってよい。

スキル本体の指示文は英語でも、**出力例は日本語を正本**とする（エージェントが形をコピーしやすくするため）。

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

## 出力テンプレ（日本語・正本）

ユーザー向けレポートはこの形に沿える。中身は都度リポジトリを読んで埋める。`EXIT_MET` はそのセッションで `exit-check` を回したときだけ書く。

```markdown
## 1. 対外の製品定義

Bunchou は論文執筆アプリではなく、**組版パイプライン**（原稿テキストと document class JSON から PDF を出す）です。README の「manuscript in, PDF out」および `docs/house-style-platform-plan.md` の publishing platform 定義に合わせ、推敲 UI や投稿ポータルは製品の中心に含めません。

## 2. Layout engine（汎用 API）

学会名を Swift に埋め込まず、`pageStyle`・`band-<slot>:`・`trim:` などで切り替えます。`docs/page-band-spec.md` の Implementation status 時点で、六スロット帯・folio スロット・runningMark・submission/final の PageBoxSet は **Shipped** です。投稿用プロファイルが folio を載せないのは仕様上の使い分けであり、API 欠落ではありません。

## 3. Reference publication profiles（公式）

`house-style-execution-plan.json` の `product_goal.reference_profiles` と、`tools/run_house_style_smoke.sh` が typeset する repr／`paper-sample`／layout-fill が公式の参照です（例: `article-2col-tight`, `article-2col-compact`）。バンドル同梱は `article` のみで、その他は `examples/styles/*.json` です。

## 4. Platform closure

`./tools/house_style_execution_ctl.sh exit-check` は計画・`swift test`・math verify・reference smoke の AND です。保証の重心は **投稿用** の `platform_closure_ids`（J1–J16 のうち J17 除く、T1・T3–T9 等）にあり、`out_of_scope_ids` の **J17**（最終刷り・ランニング・ページ番号の見本行）は **意図的スキップ** で closure の約束に含めません。

### 最終刊行・ランニング・ページ番号

| 観点 | (2) エンジン | (3) 公式プロファイル | (4) 検収 |
| --- | --- | --- | --- |
| ページ番号 | スロット `source: folio` あり | 投稿用は folio なしが前提 | **T4**（番号なし）適合 |
| ランニング | `runningMark` と `band-*:` あり | 帯は幾何＋原稿リテラルで足せる | **J17** は対象外 |
| 最終 trim | `trim: final` と TrimBox あり | 最終誌公式プロファイルは未閉じ | **J17** は `out_of_scope` |

**学会向け Swift 分岐:** 不要。`examples/styles`・行列・`band-*:` に載せ、`house-style-platform-plan.md` どおり Swift 分岐は増やさない。
```

英語ユーザー向けは見出し例: `## 1. Product definition（対外の製品定義）` のように対訳を括弧で足すか、完全英訳見出しに置換してよい。表の列名 `(2) Engine` 等も同様。

## 層の混同禁止（エージェント向け）

| 層 | ユーザーに答えること | 答えないこと |
| --- | --- | --- |
| 1 | 製品として何を約束するか | 行列 ID だけの羅列 |
| 2 | エンジンに能力があるか（IPSJ が使うかは別） | 「学会公式サポート」の宣言 |
| 3 | リポジトリが smoke／文書で公式に持つ profile | ありうる全会誌の網羅 |
| 4 | closure で緑にする行・Stage | ユーザーが依頼していない実装バックログ |

**意図的スキップ**（`out_of_scope_ids`、行列「対象外」）と **エンジン未実装**は別物と明示する。

**投稿 vs 最終:** T4 は投稿用（ページ番号なし）。J17 は最終原稿見本で closure 外。表で分ける。

## 短い質問への出し方

一部分だけ聞かれたらその層を先に答え、他層との関係を一文足す。学会・最終刊行に触れたら **学会向け Swift 分岐** の一行は省略しない。

## 質問例と出力の切り口（ユーザー向けの言い方）

| ユーザーの質問 | 主に書く層 | ユーザー向けの要点（日本語例） |
| --- | --- | --- |
| 「論文組版パイプラインになった？」 | 1 + 4 | 「執筆ツールではなく原稿→PDF のパイプライン。投稿向け closure が約束する範囲まで公式に閉じている。」 |
| 「最終刊行は未実装？」 | 2 + 表 + 4 | 「帯・folio の仕組みはある。IPSJ 最終刊行を公式 profile として検収していない（J17 対象外）。」 |
| 「学会向けをコードに書く必要ある？」 | 2–3 + 一行 | 「Swift 分岐は不要。JSON と `band-*:` で足す設計。」 |
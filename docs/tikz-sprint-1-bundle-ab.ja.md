# スプリント 1：束 A（shade/pattern）+ 束 B 一部（交点・fit）

**ゴール（このチャット）:** マニュアル規範の TikZ 描画意味論を TeX マクロ無し frontend で埋めていく。そのうえで本スプリントは [tikz-intentional-skips.ja.md](tikz-intentional-skips.ja.md) の推奨順どおり **ペイント基盤と交点・fit** に着手する。対外は **semantic compatibility（PGF/TikZ マニュアルベース）** とし、LaTeX `tikzpicture` ソース互換は謳わない。

**スプリント完了の定義:** 下表の行 ID すべてがゲート 1–5 を満たし、`./tools/run_tikz_verify.sh` が緑。行列の当該行が `実装済み` で `skip_reason: null`。

ゲート（[tikz-intentional-skips.ja.md](tikz-intentional-skips.ja.md) と同じ）:

1. Picture AST に construct が載る（TeX マクロ実行なし）
2. PictureLower → Drawing IR → PicturePaint（組版 PDF 経路）で幾何・ペイントが出る
3. `fixtures/tikz-corpus/` に `test_id` のケースを追加し、`./tools/run_tikz_verify.sh` が緑
4. `docs/tikz-coverage-matrix.json` の `status` を更新し `skip_reason` を `null` にする（英語 `skip_reason` 文言も同期）
5. 仕様を狭めた場合は `docs/tikz-scope.md` の Implementation baseline / addendum を更新

---

## スプリントに入れる行 ID（8 行）

| 順 | ID | test_id | スプリント内 PR | 備考 |
|----|-----|---------|-----------------|------|
| 0 | *(基盤)* | — | **PR-TZ-IR-PAINT** | 行列行ではない。以降の行の前提。 |
| 1 | TZ-P12 | path-shade-axial | PR-TZ-P12 | 束 A の根 |
| 2 | TZ-LIB-shadings | lib-shadings | PR-TZ-P12 | P12 と同一 PR（コーパス一体） |
| 3 | TZ-P13 | path-shadedraw | PR-TZ-P13 | P12 依存 |
| 4 | TZ-P14 | path-pattern-fill | PR-TZ-P14 | P09 済み前提 |
| 5 | TZ-LIB-patterns | lib-patterns | PR-TZ-P14 | P14 と同一 PR |
| 6 | TZ-LIB-fit | lib-fit | PR-TZ-FIT | N01 済み。ペイント軸と並行可 |
| 7 | TZ-C06 | coord-intersection | PR-TZ-IX | P10 済み前提 |
| 8 | TZ-LIB-intersections | lib-intersections | PR-TZ-IX | C06 と同一 PR |

### スプリント外（同束だが次スプリントへ）

| ID | test_id | 理由 |
|----|---------|------|
| TZ-LIB-fadings | lib-fadings | 束 A に含むが、フェードリソース宣言・ソフトマスクと P12 の PDF 配線が別塊。**P12 完了後**に独立 PR で取る（P13 には不要）。 |

### 依存グラフ（マージ順）

```mermaid
flowchart TB
  IR[PR-TZ-IR-PAINT]
  P12[PR-TZ-P12]
  P13[PR-TZ-P13]
  P14[PR-TZ-P14]
  FIT[PR-TZ-FIT]
  IX[PR-TZ-IX]
  IR --> P12
  P12 --> P13
  IR --> P14
  IR --> FIT
  IR --> IX
  P12 -.->|named paths 共有| IX
```

- **独立（trunk から分叉）:** PR-TZ-IR-PAINT の後、PR-TZ-FIT と PR-TZ-P14 は P12 完了を待たず着手可能（ただし IR 拡張は PR-TZ-IR-PAINT 必須）。
- **直列:** PR-TZ-P12 → PR-TZ-P13。
- **レビュー待ち（UI 相当なし、設計ゲート）:** PR-TZ-IX は交点ソルバの API が固まった時点で一度方針確認推奨（セグメント近似と Bezier の扱い）。

---

## PR 単位の変更と検証

### PR-TZ-IR-PAINT — Drawing IR と paint 配線

**触るファイル（想定）:** `DrawingIR.swift`, `PicturePaint.swift`, `PictureLower.swift`（fill 既存経路の整理）, `Typesetter.swift` / `PDFWriter.swift`（組版 PDF が shade/pattern を出すなら）, `MathLayout.swift`（diagram 経路）

**1 変更:** device-neutral な `shade` / `pattern` コマンドと、既存 `fillPath` と同列の paint ハンドラ。

**検証:**

| 種別 | 内容 |
|------|------|
| unit | `DrawingCommand`  encode/decode 相当の等値テスト、または lower の smoke（既存 corpus 35 件 bbox 退行なし） |
| live | `swift test --filter TikZCorpus` 全件緑 |
| perf | 計測しない（ゲート対象外） |

---

## 行ごとの完了条件（AST → lower → corpus → matrix）

以下、「マニュアル最小サブセット」は v1 で **意図的に狭める場合** の境界。狭めたらゲート 5 で `tikz-scope.md` に 1 段落追記する。

### TZ-P12 + TZ-LIB-shadings（PR-TZ-P12）

| 層 | 完了条件 |
|----|----------|
| **AST** | `PathSpec` に shade 用メタデータ（例: `ShadeSpec`: axial vs radial、色 stop、`shading=name` 参照）を追加。`PathAction.shade` の path がセグメント付きで parse される。`\usetikzlibrary{shadings}` は parse 時に **no-op 登録** または built-in カタログにマップ（TeX 実行なし）。 |
| **parse** | `PictureParse`: `\shade`, `\shade[...]` の bracket keys — **必須:** `top color` / `bottom color`（axial、矩形パス）, `inner color` / `outer color`（radial、円パス）, `left color` / `right color`（axial 横）; **LIB-shadings:** `shading=axis` および `ball color` / `axis lines` 等、コーパスで使う 2 種以上の名前付き shading。 |
| **lower** | 閉じたパスに対し `DrawingCommand.shadePath`（新規）を emit。transform スタック・clip スタックを fill と同様に尊重。bbox にパス外形を含める。 |
| **paint** | PDF で axial / radial の **シェーディングパターン**（または TikZ と視覚同等の近似）が矩形/円領域に出る。単色 `\fill` コーパスは退行しない。 |
| **corpus** | `manifest.json` に `path-shade-axial`, `lib-shadings` を追加。各 `picture_source` は `tex` と同等の最小図。`tikz_dual_render.py` で reference PDF + `reference-bbox.json` 更新。 |
| **matrix** | `TZ-P12`, `TZ-LIB-shadings` → `実装済み`, `skip_reason: null`。`tikz-intentional-skips.ja.md` / `.md` から当該行を削除または実装済み注記。 |

**マニュアル最小サブセット（ゲート 5 用）:** 関数シェード（`shading=function`）と 3 色以上の任意 stop 列は **未対応のまま** documentation 可。コーパスはマニュアル図に近い 2–3 ケースに限定。

---

### TZ-P13（PR-TZ-P13）

| 層 | 完了条件 |
|----|----------|
| **AST** | 同一 `PathSpec` で `action: .shade` と stroke オプション共存、または `PathAction` に `.shadeDraw` を追加（どちらか一方に統一し parse/lower で一貫）。 |
| **parse** | `\shadedraw` + 矢印・dashed 等は **コーパス範囲のみ**（例: 矩形 shade + `draw=black`）。 |
| **lower** | 1 path から `shadePath` + `strokePolyline`（既存）の順序が TikZ と同様（先塗り後線）。 |
| **corpus** | `path-shadedraw` 1 件、reference 生成。 |
| **matrix** | `TZ-P13` を実装済みに。 |

---

### TZ-P14 + TZ-LIB-patterns（PR-TZ-P14）

| 層 | 完了条件 |
|----|----------|
| **AST** | `PatternSpec`: 組み込み pattern 名、`color` / `transform`（コーパスで使う分）。`PathAction.pattern`。 |
| **parse** | `\pattern`, `\pattern[...]`; `\usetikzlibrary{patterns}`; **必須 pattern 名:** `north east lines`, `dots`, `grid`（3 つ）。`patterns.meta` の独自 DSL 全体は未対応可。 |
| **lower** | `DrawingCommand.patternFill`（新規）: 閉パス + tiling pattern。 |
| **paint** | PDF **tiling pattern** または等価な繰り返し fill。 |
| **corpus** | `path-pattern-fill`, `lib-patterns`（2 ケースでも可: 1 つは P14 行、1 つは LIB 行を兼ねるなら `matrix_ids` を両方付与）。 |
| **matrix** | `TZ-P14`, `TZ-LIB-patterns` 実装済み。 |

**マニュアル最小サブセット:** `patterns.meta` のカスタム tile 定義は次スプリント。

---

### TZ-LIB-fit（PR-TZ-FIT）

| 層 | 完了条件 |
|----|----------|
| **AST** | `PictureElement.fitNode(FitNodeSpec)`: `fit=(n1)(n2)...`, 外観 keys（`inner sep`, `draw`, `fill` のうちコーパス分）。 |
| **parse** | `\node[fit=(a)(b), draw, inner sep=2pt] {};` — **参照ノードは既存 `NodeSpec.id` または `\coordinate (a)`**。 |
| **lower** | 参照ノードの **border box**（`outer sep` 込み）の union → 矩形（v1 は **axis-aligned hull**、TikZ `fit` のデフォルト矩形と一致する例のみコーパス化）。`emitNode` + 任意 `fillPath`/`draw`。 |
| **corpus** | `lib-fit` 1 件（2 ノードを囲む矩形）。 |
| **matrix** | `TZ-LIB-fit` 実装済み。 |

**前提データ:** lower 時 **ノード id レジストリ**（座標だけでなく bbox）。fit 実装が intersections の `name path` レジストリと型を共有できるよう **Foundational:** `PictureBuildContext` 的な 1-pass または 2-pass（先にノード登録）を PR 説明に明記。

**マニュアル最小サブセット:** `rotate fit`, `circle` fit, `ellipse` fit は未対応可。

---

### TZ-C06 + TZ-LIB-intersections（PR-TZ-IX）

| 層 | 完了条件 |
|----|----------|
| **AST** | `Coordinate.intersection(index:name, of:[pathName...])`; path 側 `PathNameSpec`（`name path=`）; `intersections` ライブラリ scope のキー `name intersections=`。 |
| **parse** | `\usetikzlibrary{intersections}`; `\path[name path=foo] ...`; `\path[name intersections={of=foo and bar}]; \coordinate (i) at (intersection-1);` **および** 交点を使った `\draw` 1 本。 |
| **lower** | **Path レジストリ:** 名前付き path をセグメント列（line + arc + cubic、v1 では line/arc 必須、cubic は flatten 近似可）で保持。交点ソルバ: 2 path の最初の **有意な** 交点（コーパスは `intersection-1` のみ必須）。解決済み座標は `resolve(Coordinate)` に統合。 |
| **corpus** | `coord-intersection`（座標行）+ `lib-intersections`（ライブラリ行）— **同一 tex でも可**（2 test_id に同じ `picture_source` を重ねない。別シナリオ推奨）。 |
| **matrix** | `TZ-C06`, `TZ-LIB-intersections` 実装済み。 |

**マニュアル最小サブセット:** `sort by`, `by`, `total`, 3 本以上の path、Bezier–Bezier の厳密解は未対応可（文書化）。

**TZ-C01 / TZ-N01 既存:** 名前付き `\coordinate (A)` は **座標レジストリ** に載せる（交点以外でも fit/ix で必須）。

---

## コーパス追加チェックリスト（各行共通）

各行について `test_id` ごとに:

1. `fixtures/tikz-corpus/<test_id>.tex` — standalone + tikz（既存と同型）
2. `manifest.json` — `id`, `matrix_ids`, `picture_source`, `metrics.bbox_cm`, `enabled: true`
3. `python3 tools/tikz_dual_render.py` — reference PDF + `reference-bbox.json`
4. `swift test --filter TikZCorpus` — bbox 許容 `bbox_tolerance_pt` 内
5. （推奨・P12/P14）PDF に Shading/Pattern 辞書が含まれることを **手動または将来の構造 assert** で一度確認（現行 CI は bbox のみ。shade が bbox だけでは弱いので PR-TZ-P12 の DoD に「reference PDF 目視 1 回」を運用で足す）

---

## 対外文言（スプリント末）

`README` または `tikz-scope.md` 先頭付近に追記:

- Bunchou の TikZ 対応は **PGF/TikZ マニュアルに基づく描画意味論の実装（semantic compatibility）** であり、`pdflatex` / `lualatex` に `\begin{tikzpicture}` を渡したときの **ソースレベル互換** を保証しない。

---

## 未証明のまま残るもの

- **TZ-LIB-fadings** — 次スプリント。
- **コーパス検証** — 現状 bbox のみ。シェード/パターンの画素一致は自動化されていない（推奨 follow-up: `verify_tikz_corpus.py` にオプション PDF 構造チェック）。
- **patterns.meta / function shadings / fit 非矩形** — 上記サブセット外は引き続きスキップ相当の挙動（parse エラーまたは明示未対応）でよいが、マトリクス行は「実装済み」にしない。

---

## 着手 GO の合図

オペレータが「GO」したら **PR-TZ-IR-PAINT** から順に実装。並行するなら **PR-TZ-FIT** は IR 完了後、**PR-TZ-IX** は path レジストリ API を P12 側と共有する設計を先に 1 段落で確定してから。
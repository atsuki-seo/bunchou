# TikZ カバレッジ統合実行案

**ゴール:** 意図的スキップ残 36 行（束 A〜H）を、依存・検証・並列可能性が追える **フェーズ列** に落とし、「次に何の TZ 行を、何の順で、何で検証するか」を一意に決める。

**正本:** 機械可読な計画は [`tikz-execution-plan.json`](tikz-execution-plan.json)。行列は [`tikz-coverage-matrix.json`](tikz-coverage-matrix.json)。束の説明は [`tikz-intentional-skips.ja.md`](tikz-intentional-skips.ja.md)。完了ゲート 1–5 は [`tikz-sprint-1-bundle-ab.ja.md`](tikz-sprint-1-bundle-ab.ja.md) と同型。

**現状ベースライン:** スプリント 1 完了（TZ-P12–P14, TZ-LIB-shadings/patterns/fit/intersections, TZ-C06）。`./tools/run_tikz_verify.sh` 緑。

計画の機械検査: `./tools/verify_tikz_execution_plan.sh`

**全フェーズ走破（ラン手順）:** [`tikz-execution-runbook.ja.md`](tikz-execution-runbook.ja.md) — ドライバ `./tools/tikz_execution_ctl.sh`、`exit-check` が `EXIT_MET` まで反復。

---

## プロダクトゴール（決定）

| 項目 | 内容 |
|------|------|
| **採用** | **B — 行列の意図的スキップを全解消**（図プロダクトとして TikZ カバレッジ行列を埋め切る） |
| **束 F（datavis）** | **必須** — `phase-F-plot-file` → `phase-F-datavis` |
| **束 G（graph / tree / graphdrawing）** | **必須** — `phase-G1` → `phase-G2` / `phase-G3`（D1 完了後に G1 着手） |
| **完了定義** | 本計画の **16 フェーズすべて** 完了 + `verify_tikz_execution_plan.sh` が「残スキップ 0 行」を満たすまで行列を更新 |

**却下した方針（参考）:** journal 向けに B–D だけ先にやり F/G を別線に残す **ゴール A**。図をプロダクトとして一本化するなら、datavis・graphdrawing も後回しにしない。

**決定済み（運用）:** **CI ゲート**は当面 **bbox**（`TikZCorpus` + `verify_tikz_corpus.py`）。**試験導入**として `tools/verify_tikz_pdf_structure.py` が shade/pattern コーパスの **LaTeX 参照 PDF** に `/Shading`・`/Pattern` があることを確認（`run_tikz_verify.sh` に同梱）。Bunchou 出力 PDF への必須化は diagram PDF が CI に載った時点。1 フェーズ = 1 PR は **厳守**。

**決定済み（patterns.meta）:** 行列行 **`TZ-LIB-patterns-meta`**（意図的スキップ）を追加。ゴール B の 16 フェーズには含めず `permanent_skip_ids` で追跡。実装するときは専用フェーズを計画 JSON に足してから permanent を外す（`explicitly_out_of_plan` 参照）。

---

## 検証ルール（`verify_tikz_execution_plan.sh`）

1. 計画 JSON の各 `matrix_ids` は行列に存在する。
2. フェーズの `matrix_ids` の **集合** は、行列で `status == 意図的スキップ` の行 ID の集合と一致する（**実装済みは含めない**。スプリント完了で status が変わったら計画 JSON を更新する）。
3. `permanent_skip_ids`（任意・現状空）は意図的スキップのまま行列に残し、フェーズ union からは除外できる。永久スキップ行を導入するときは JSON と本節を同時更新する。
4. 各フェーズの `depends_on_phases` は有向非巡回グラフを壊さない（`milestone-sprint1` を根とする）。

**フェーズ完了の DoD（ゲート 1–5）:** Picture AST → lower/IR/paint → `fixtures/tikz-corpus/` + `./tools/run_tikz_verify.sh` 緑 → 行列 `実装済み` / `skip_reason: null` → 必要なら `tikz-scope.md` addendum。

---

## 実験（spike）と採用案

### 1. フェーズ粒度（3–8 行 vs 10+ 行）

**測定（`.scratch/tikz-spikes/phase-granularity.json`）:** 意図的スキップ 36 行の `depends` 平均 1.17、スキップ間内部依存平均 0.53、1 行あたり内部依存最大 2。束サイズは A:1, B:5, C:6, D:6, E:1, F:4, G:9, H:4。

**採用:** フェーズあたり **3–6 行を目安、上限 6 行**。9 行の束 G は 3 フェーズ（各 3 行）に分割。1 行フェーズ（A・E・C3・F-file）はクリティカルパス上の単発のみ。10+ 行を 1 フェーズにまとめる案は **却下**（1 回の `run_tikz_verify.sh` 退行で blame する行数が増え、レビュー負荷が矩阵の低依存密度の利点を殺す）。

### 2. TZ-LIB-fadings / patterns.meta と sprint 1 paint 経路

**測定:**

- **Shading + tiling pattern:** スプリント 1 で `PDFWriter` の `/Shading` + `sh`、tiling `/Pattern` 経路あり（`path-shade-axial` 等）。`.scratch/tikz-spikes/pdf-shade-pattern-spike.py` の最小 PDF でも同構造を確認。
- **Fadings（ソフトマスク）:** `.scratch/tikz-spikes/out/fading-softmask-spike.pdf` は `/ExtGState` + `/ca` のみ。**`/SMask` は現行 `PDFWriter` に未配線**（コード検索でも SoftMask なし）。
- **patterns.meta:** `PictureParse` / paint に `patterns.meta` DSL なし。スプリント 1 DoD で明示的に次送り。

**採用:** `TZ-LIB-fadings` は **phase-A-fadings** で、Drawing IR にマスク付き fill（ExtGState/SMask または同等）を **shadePath とは別コマンド** として載せる。`patterns.meta` は行列行が無いため **専用フェーズ候補として計画外**（`tikz-execution-plan.json` の `explicitly_out_of_plan`）。sprint 1 の builtin pattern のみで TZ-P14 / TZ-LIB-patterns は閉じ済み。

### 3. 束 G — graph / graphdrawing フロントエンド

**測定:** `PictureParse.swift` に `\graph` / `child` / `datavisualization` トークン処理なし（パースは未対応コマンドで停止する想定）。`.scratch/tikz-spikes/adapter-sketch.swift` は matrix→path 展開のスケッチのみ。

**採用:** 「同一 Picture AST に path だけ足す」案は **却下**。**専用フロントエンド**（`graph` / `child` / GD 指定を Picture AST の要素列へ展開）を **phase-G1** の設計前提とする。フルレイアウトエンジンは G3。tikzcd 既存経路とは別モジュール境界を推奨。

**行列注意:** `TZ-M04` と `TZ-LIB-graphs` は相互 `depends`。実装順は **常に M04 機能 → LIB 鏡行** を同一フェーズ内で固定（計画では phase-G1 に両方含む）。

---

## フェーズ一覧

`parallel_group`: **wave-1** は `milestone-sprint1` 直後に並列着手しうる。**wave-2** は B1/C1 完了後。**track-F / track-G** はプロダクト必須だが、G1 は **D1 完了後**（配置基盤）。F は sprint1 直後から並列可。H も必須（優先度を下げない）。

| フェーズ ID | 名前 | TZ 行 ID | test_id | 前提フェーズ | 並列 | 主なレイヤ | 検証 |
|-------------|------|----------|---------|--------------|------|------------|------|
| `milestone-sprint1` | スプリント 1 済 | （実装済み 8 行・計画 union 外） | 既存コーパス | — | — | IR/paint/parse | `./tools/run_tikz_verify.sh` |
| `phase-A-fadings` | フェード LIB | TZ-LIB-fadings | lib-fadings | sprint1 | wave-1 | parse, lower, IR, paint, PDF | 同上 |
| `phase-B1-barycentric-canvas` | 重心・キャンバス | TZ-C05, TZ-C03 | coord-barycentric, coord-canvas-clip | sprint1 | wave-1 | parse, lower, IR | 同上 |
| `phase-B2-coord-projection-libs` | 射影 LIB | TZ-LIB-through, TZ-LIB-perspective, TZ-LIB-3d | lib-through, lib-perspective, lib-3d-projection | B1 | wave-2 | parse, lower, IR | 同上 |
| `phase-C1-path-angle` | angle パス | TZ-P06, TZ-LIB-angles | path-angle-parabola, lib-angles | sprint1 | wave-1 | parse, lower, IR, paint | 同上 |
| `phase-C2-decorations` | 装飾 | TZ-D01, TZ-D02, TZ-LIB-decorations | deco-path-snake, deco-brace-text, lib-decorations | C1 | wave-2 | parse, lower, IR, paint | 同上 |
| `phase-C3-path-complex` | 複雑パス | TZ-P15 | path-double-complex | sprint1 | wave-1 | lower, IR | 同上 |
| `phase-D1-positioning` | 配置 | TZ-N07, TZ-LIB-positioning | node-positioning-lib, lib-positioning | sprint1 | wave-1 | parse, lower, IR | 同上 |
| `phase-D2-shapes-shadows` | shapes・影 | TZ-LIB-shapes, TZ-LIB-shadows | lib-shapes, lib-shadows | sprint1 | wave-1 | parse, lower, IR, paint | 同上 |
| `phase-D3-arrows-meta` | arrows.meta | TZ-A04, TZ-LIB-arrows.meta | tips-meta-edge, lib-arrows-meta | sprint1 | wave-1 | parse, lower, IR, paint | 同上 |
| `phase-E-tikzset-inherit` | tikzset 継承 | TZ-T04 | xfm-tikzset-inherit | sprint1 | wave-1 | parse, lower | 同上 |
| `phase-H-misc-libs` | 単発 LIB | TZ-LIB-backgrounds, TZ-LIB-bbox, TZ-LIB-spy, TZ-LIB-svg.path | lib-backgrounds, lib-bbox, lib-spy, lib-svg-path | sprint1 | wave-1 | parse, lower, IR, paint | 同上 |
| `phase-F-plot-file` | plot ファイル | TZ-PL02 | plot-table-file | sprint1 | track-F | parse, lower, IR | 同上 |
| `phase-F-datavis` | datavis | TZ-PL03, TZ-PL04, TZ-LIB-datavis | datavis-axes-ticks, datavis-charts, lib-datavis | F-file | track-F | parse, lower, IR, paint | 同上 |
| `phase-G1-graph-syntax` | graph 構文 | TZ-M04, TZ-LIB-graphs, TZ-LIB-quotes | graph-decl-edges, lib-graphs, lib-quotes | sprint1, D1 | track-G | parse, lower, IR | 同上 |
| `phase-G2-trees` | 木・mindmap | TZ-M03, TZ-LIB-trees, TZ-LIB-mindmap | tree-child-growth, lib-trees, lib-mindmap | G1 | track-G | parse, lower, IR | 同上 |
| `phase-G3-graphdrawing` | GD レイアウト | TZ-GD01, TZ-GD02, TZ-LIB-graphdrawing | gd-layered-coords, gd-layout-suite, lib-graphdrawing | G1 | track-G | parse, lower, IR, paint | 同上 |

---

## 依存グラフ（フェーズ）

プロダクト完了まで **全フェーズ必須**。スケジュール上のクリティカルパスは依存の長い鎖2本（下記）と、その間に並列できる wave-1 作業が共存する。

```mermaid
flowchart TB
  MS[[milestone-sprint1]]

  subgraph core["座標・装飾・配置（早めに揃える鎖）"]
    B1[phase-B1-barycentric-canvas]
    B2[phase-B2-coord-projection-libs]
    C1[phase-C1-path-angle]
    C2[phase-C2-decorations]
    D1[phase-D1-positioning]
    B1 --> B2 --> C1 --> C2 --> D1
  end

  subgraph wave1["wave-1 並列（いずれも必須）"]
    A[phase-A-fadings]
    C3[phase-C3-path-complex]
    D2[phase-D2-shapes-shadows]
    D3[phase-D3-arrows-meta]
    E[phase-E-tikzset-inherit]
    H[phase-H-misc-libs]
  end

  subgraph trackF["束 F 必須"]
    F1[phase-F-plot-file]
    F2[phase-F-datavis]
    F1 --> F2
  end

  subgraph trackG["束 G 必須"]
    G1[phase-G1-graph-syntax]
    G2[phase-G2-trees]
    G3[phase-G3-graphdrawing]
    G1 --> G2
    G1 --> G3
  end

  MS --> core
  MS --> A
  MS --> C3
  MS --> D2
  MS --> D3
  MS --> E
  MS --> H
  MS --> F1
  D1 --> G1
```

**クリティカルパス（長さの目安）:**  
- **鎖 1:** `B1 → B2 → C1 → C2 → D1 → G1 → G3`（graphdrawing まで。G2 は G1 と並列尾）  
- **鎖 2:** `F1 → F2`（sprint1 から F1 を切れば MS から 2 ホップ）  

どちらも終わるまでプロダクト未完了。wave-1 の A/C3/D2/D3/E/H は上記を塞がない範囲で並列。

---

## プロダクト外（行列にまだ無いもの）

| 項目 | 扱い |
|------|------|
| **patterns.meta** カスタム tile | スプリント 1 で TZ-P14/LIB-patterns は閉じ済み。**meta DSL** は行列行が無いため本 16 フェーズには含めない。必要なら行列を先に更新 |

---

## 着手順（ゴール B — 全フェーズ必須）

1. **wave-1 並列:** B1, C1, D1, D2, D3, A-fadings, E, C3, H, **F1**（同時に切れるだけ切る）
2. **wave-2:** B2, C2
3. **F 完結:** F2（F1 後。wave-1 で F1 を済ませていれば続けて）
4. **G 系列:** D1 後 **G1 → G2 と G3**（G2/G3 は G1 後に並列可）

各行完了時は **必ず** `verify_tikz_execution_plan.sh` と `run_tikz_verify.sh` を緑にする。36 行すべて実装済みになったら、計画 JSON からフェーズを「完了アーカイブ」するか次版計画に移す（union ルールに従う）。

---

## 走破モード（単一依頼で 16 フェーズ）

1 フェーズごとの依頼ではなく、**exit predicate まで自律反復**する場合はラン手順書に従う。各ループの先頭で:

```bash
./tools/tikz_execution_ctl.sh next
./tools/tikz_execution_ctl.sh describe "$(./tools/tikz_execution_ctl.sh next)"
```

実装後 `exit-check`。`EXIT_MET` 以外は次フェーズへ。**停止は dead end のみ**（ラン手順書の plateau 規則）。

---

## 英語要約

[`tikz-execution-plan.md`](tikz-execution-plan.md)
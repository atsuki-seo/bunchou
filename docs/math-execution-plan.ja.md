# 数式カバレッジ統合実行案（フェーズ 1–3）

**ゴール:** 学会原稿（`examples/paper-sample.txt`）と house-style 必須行の数式を、意図的スキップと部分実装の境界が追える **短いフェーズ列** に落とす。TikZ の `tikz-execution-plan` と同型だが、初版は **16 フェーズ全体は作らない**。

**正本:** [`math-execution-plan.json`](math-execution-plan.json)、行列 [`math-coverage-matrix.json`](math-coverage-matrix.json)、スコープ [`math-scope.md`](math-scope.md)。

**現状ベースライン:** `fixtures/math-corpus/manifest.json` 3 ケース + `reference-bbox.json`（LuaLaTeX 計測）。`./tools/verify_math_execution_plan.sh` が plan ⊆ matrix と重複 ID を検査する。

---

## プロダクトゴール（決定: **B**）

**house-style + `examples/paper-sample.txt` 数式閉包。** 意図的スキップは 3 行（`MX-SK01`, `MX-SK02`, `MX-N02`）。`goal_b_closure_ids`（N01–N03, S04–S05）は実装済みまたは明示スキップで閉じる。

検証:

```bash
./tools/run_math_verify.sh
```

---

## クリティカルパス（TikZ chain ヒント）

依存の要:

```
MX-S01 cramped  →  MX-S02 mathGlue  →  MX-S07 align&  →  MX-S08 delimiters  →  MX-R02 sqrt[n]
```

`MX-DG*`（diagram）は Picture スプリントと共有。数式単独走破では `explicitly_out_of_plan` に `MX-DG02` を置く。

---

## フェーズ 1–3

### Phase 1 — spacing / style (`phase-1-spacing-style`)

| matrix_id | 行要旨 |
|-----------|--------|
| MX-S01 | `MathStyle.cramped` を TeX と同型に |
| MX-S02 | Appendix G 相当の `mathGlue` |
| MX-S03 | `\displaystyle` / `\textstyle` が後続トークンを包む |

**DoD:** `math-frac-inline` の box が許容内。γ 行のインラインリレーション間隔が observe で改善。

### Phase 2 — align (`phase-2-align`)

| matrix_id | 行要旨 |
|-----------|--------|
| MX-S07 | `&` 列揃え（現状は `layoutMatrix` と同一） |
| MX-E03 | align 系環境のレイアウト仕様確定 |

**DoD:** `math-align-one-row` の幅が LaTeX 参照レーンに近づく（現状 Bunchou 5.3pt vs TeX ~39pt）。

### Phase 3 — delimiters / radicals (`phase-3-delimiters-radicals`)

| matrix_id | 行要旨 |
|-----------|--------|
| MX-S08 | 伸長可能な delimiter |
| MX-R02 | `\sqrt[n]` |
| MX-D01 | left/right 回帰 |

**DoD:** `math-delimiter-frac` コーパス緑。

---

## 検証（v1）

`./tools/verify_math_execution_plan.sh`:

1. 各フェーズの `matrix_ids` が行列に存在する。
2. フェーズ間で `matrix_ids` の重複がない。

将来: TikZ と同様に「意図的スキップ集合 = フェーズ union」を足す。

---

## 一次 inventory 要約

**実装済み（paper-sample で使用）:** frac, sqrt, left/right, pmatrix/cases, align パース, mathrm/演算子, 大型演算子 limits, diagram→Picture, display 数式配置。

**部分実装:** cramped 自返り、mathGlue 簡略、`\sqrt[n]` 無視、未知 `begin` フォールバック、`\end` 境界、align の `&`、delimiter 単一スケール、displaystyle 空 body。

**未実装（行列登録済み）:** accents, equation tag/numbering, array/multline 等。

詳細表は [`math-scope.md`](math-scope.md#implementation-inventory-mathparse--mathlayout-vs-manuscripts)。
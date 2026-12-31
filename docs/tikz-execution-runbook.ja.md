# TikZ 実行ラン — 全フェーズ走破手順

計画正本: [`tikz-execution-plan.json`](tikz-execution-plan.json) / 説明: [`tikz-execution-plan.ja.md`](tikz-execution-plan.ja.md)

**プロダクトゴール B（確定）:** 意図的スキップ 36 行をすべて実装済みにし、16 フェーズを走り切る。

---

## 終了条件（exit predicate）

次が **すべて** 真のときのみ完了:

1. `docs/tikz-coverage-matrix.json` で `status == 意図的スキップ` の行が **0**
2. 計画の 16 フェーズすべてで、当該 `matrix_ids` が **実装済み**
3. `./tools/run_tikz_verify.sh` が緑
4. `./tools/verify_tikz_execution_plan.sh` が緑（残スキップ 0 のときフェーズ union は空になる運用 — その場合は計画を `completed_at` 付きの完了アーカイブに移す。走破中は常に 36 行 union）

機械確認: `./tools/tikz_execution_ctl.sh exit-check` → `EXIT_MET`

---

## ドライバ

```bash
./tools/tikz_execution_ctl.sh status      # 全フェーズ done/ready/blocked
./tools/tikz_execution_ctl.sh ready     # 着手可能フェーズ一覧
./tools/tikz_execution_ctl.sh next        # 単一エージェント走破用: 次の 1 フェーズ ID
./tools/tikz_execution_ctl.sh describe phase-D1-positioning
./tools/tikz_execution_ctl.sh exit-check
```

フェーズ完了は **行列の status** から自動判定（`matrix_ids` がすべて `実装済み`）。手動フラグファイルは使わない。

**単一エージェントの推奨順:** 各 `next` は `execution_serial_order` が最小の ready フェーズ（D1 を先にし G1 の前提を早く満たす）。並列 PR を人間が切る場合は同じ `ready` 一覧から複数選んでよい。

---

## 1 イテレーション（1 フェーズ）

チェックリスト:

- [ ] `./tools/tikz_execution_ctl.sh next` で phase ID を確定
- [ ] `./tools/tikz_execution_ctl.sh describe <id>` で `matrix_ids` / `test_id` / `layers` を確認
- [ ] 当該フェーズに必要なら `.scratch/tikz-spikes/` で spike → 採用を PR 説明に 1 行
- [ ] 実装: ゲート 1–5（[`tikz-sprint-1-bundle-ab.ja.md`](tikz-sprint-1-bundle-ab.ja.md)）
- [ ] `./tools/run_tikz_verify.sh` 緑
- [ ] `./tools/verify_tikz_execution_plan.sh` 緑（走破中）
- [ ] （推奨）1 フェーズ = 1 コミット / 1 PR
- [ ] `./tools/tikz_execution_ctl.sh exit-check` — `EXIT_OPEN` なら **止まらず** 次イテレーション

---

## 自律走破（`/poteto-mode` + Autonomous run）

**止まる条件:** `exit-check` が `EXIT_MET` のみ。

**途中で停める理由にしないもの:** 次フェーズが大きい、束 G/F が別プロジェクト級（プロダクト決定で必須）。

**plateau 時:** 同フェーズで spike を変えて再試行。3 回同じゲートで落ちる場合は `tikz-execution-plan.ja.md` に阻塞と前提見直しを 1 段落追記して次フェーズに進まない。

**副作用の許可:** verify スクリプト改善、コーパス基盤はゴールを支えるなら同一ラン内で可。

**PDF 構造 assert（決定済み）:** 主ゲートは bbox。`./tools/verify_tikz_pdf_structure.py` が shade/pattern 参照 PDF を試験チェック（`run_tikz_verify.sh` に同梱）。`lib-fadings` コーパス追加後は `tikz_pdf_structure_cases.json` の optional を満たす。

---

## 走破後

**完了済み（2026-12）:** ゴール B は `EXIT_MET` 済み。実施内容:

- [tikz-intentional-skips.ja.md](tikz-intentional-skips.ja.md) をアーカイブ化（未消化スキップ一覧は撤去）
- [tikz-execution-plan.json](tikz-execution-plan.json) を `completed_at`、`phases: []`、`archived_phases` に移行
- `patterns.meta` 追跡: [tikz-patterns-meta-followup.md](tikz-patterns-meta-followup.md)
- 検証ルール: [DEVELOPING.md](../DEVELOPING.md) の TikZ 実行計画節

---

## フェーズ列（serial order）

| order | phase ID | TZ 行数 |
|------:|----------|--------:|
| 1 | phase-D1-positioning | 2 |
| 2 | phase-B1-barycentric-canvas | 2 |
| 3 | phase-C1-path-angle | 2 |
| 4 | phase-A-fadings | 1 |
| 5 | phase-F-plot-file | 1 |
| 6 | phase-C3-path-complex | 1 |
| 7 | phase-D2-shapes-shadows | 2 |
| 8 | phase-D3-arrows-meta | 2 |
| 9 | phase-E-tikzset-inherit | 1 |
| 10 | phase-H-misc-libs | 4 |
| 11 | phase-B2-coord-projection-libs | 3 |
| 12 | phase-C2-decorations | 3 |
| 13 | phase-F-datavis | 3 |
| 14 | phase-G1-graph-syntax | 3 |
| 15 | phase-G3-graphdrawing | 3 |
| 16 | phase-G2-trees | 3 |

合計 36 行列行。
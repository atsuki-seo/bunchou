# TikZ カバレッジ：意図的スキップ（アーカイブ）

**プロダクトゴール B は完了**（`./tools/tikz_execution_ctl.sh exit-check` → `EXIT_MET`、2026 年 12 月）。

ゴール B の対象だった **意図的スキップ** 行は、すべて `docs/tikz-coverage-matrix.json` 上 **実装済み** です。未消化のスキップ一覧は本書では維持しません。

## 検証

```bash
./tools/run_tikz_verify.sh
./tools/verify_tikz_execution_plan.sh
./tools/tikz_execution_ctl.sh exit-check
```

走破後、`docs/tikz-execution-plan.json` は **version 2**・`completed_at` 付き・`phases: []`。フェーズ定義は `archived_phases` に格納。検証ルールは [DEVELOPING.md](../DEVELOPING.md)。

## スキップのまま（ゴール B 外）

| ID | 理由 |
|----|------|
| **TZ-LIB-patterns-meta** | `patterns.meta` カスタム tile DSL。計画 JSON の `permanent_skip_ids`。追跡: [tikz-patterns-meta-followup.md](tikz-patterns-meta-followup.md)。 |

## 新規行列行を上げるときのゲート

1. Picture AST（TeX マクロ実行なし）  
2. PictureLower → Drawing IR → paint  
3. コーパス `test_id`、`./tools/run_tikz_verify.sh` 緑  
4. 行列の `status` / `skip_reason`  
5. 仕様を狭めたら `docs/tikz-scope.md` addendum  

英語版: [tikz-intentional-skips.md](tikz-intentional-skips.md)。

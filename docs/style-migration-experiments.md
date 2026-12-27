# Style rename experiments

## 1. Legacy aliases vs bulk replace only

| Approach | Tests touched | Example/doc hits | Runtime surface |
| --- | --- | --- | --- |
| Canonical `style:` only (current) | Examples and docs use class ids | Short names `journal` / `taikai` / `sugaku` / `jps` no longer resolve | Only locale-neutral sample ids (`journal-2col`, `math-article`, …) |
| Alias table (removed 2026-12-27) | Legacy society short names | — | Dropped in favor of class ids only |
| `jp-*` / `en-*` prefixes (removed 2026-12-27) | Bulk rename in repo | — | Language belongs in manuscript `lang` / script mechanisms, not stylesheet names |

**Adopted (2026-12-27):** alias table removed; in-repo manuscripts and docs bulk-updated to locale-neutral class ids. External manuscripts must rename `style:` lines or pin an older Bunchou release.

## 2. `TitleBlock.isJournal` vs bundle `frontMatter`

| Approach | letter-article | conference-2col with abstract fields | Behavior source |
| --- | --- | --- | --- |
| `isJournal` heuristic | Wrong if abstract present | Conference + abstract → journal front | Title metadata |
| **`frontMatter` on bundle (shipped)** | `.letter` front placer | `.conference` even with abstract | Style name |

**Recommendation:** bundle `frontMatter` enum. `letter-article` and society samples coexist without abstract fields stealing conference layout.
# Style rename experiments

## 1. Legacy aliases vs bulk replace only

| Approach | Tests touched | Example/doc hits | Runtime surface |
| --- | --- | --- | --- |
| Canonical `style:` only (current) | Examples and docs use class ids | Legacy short names no longer resolve | `article`, `article-2col`, `article-2col-tight`, `article-2col-compact`, `letter` |
| Alias table (removed 2026-12-27) | Legacy society short names | — | Dropped in favor of class ids only |
| `jp-*` / `en-*` prefixes (removed 2026-12-27) | Bulk rename in repo | — | Language belongs in manuscript `lang` / script mechanisms, not stylesheet names |

**Adopted (2026-12-27):** alias table removed; in-repo manuscripts and docs bulk-updated to locale-neutral class ids. External manuscripts must rename `style:` lines or pin an older Bunchou release.

## 2. `TitleBlock.isJournal` vs bundle `frontMatter`

| Approach | letter | article-2col with abstract fields | Behavior source |
| --- | --- | --- | --- |
| `isJournal` heuristic | Wrong if abstract present | Two-column + abstract → research front | Title metadata |
| **`frontMatter` on bundle (shipped)** | letter front placer | conference preset even with abstract | Bundle record |

**Recommendation:** bundle `frontMatter` enum. `letter` and article samples coexist without abstract fields stealing the wrong front layout.
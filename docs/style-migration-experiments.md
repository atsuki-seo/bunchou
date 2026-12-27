# Style rename experiments

## 1. Legacy aliases vs bulk replace only

| Approach | Tests touched | Example/doc hits | Runtime surface |
| --- | --- | --- | --- |
| Alias table only | 0 if examples keep old names | 0 | `StyleRegistry.legacyAliases` + resolve canonicalization |
| Bulk replace only | 8 parser strings + 1 formal accept string | 9 example files + README | Unknown styles error at resolve |
| **Both (shipped)** | 11 test updates to generic names | examples + README on generic names | Aliases keep old manuscripts working |

**Recommendation:** keep the alias table and migrate in-repo examples/docs/tests to generic names. Tests prove both old and new names (`resolveMapsLegacyStyleAliases`). Bulk replace alone breaks external manuscripts without a coordinated release; alias-only leaves README/examples on society-specific names.

## 2. `TitleBlock.isJournal` vs bundle `frontMatter`

| Approach | letter-article | jp-conference with abstract fields | Behavior source |
| --- | --- | --- | --- |
| `isJournal` heuristic | Wrong if abstract present | Conference + abstract → journal front | Title metadata |
| **`frontMatter` on bundle (shipped)** | `.letter` front placer | `.conference` even with abstract | Style name |

**Recommendation:** bundle `frontMatter` enum. `letter-article` and jp-* coexist without abstract fields stealing conference layout.
# Back matter: structural blocks vs profile heading aliases

## Option A — Structural fences

```markdown
```bunchou-acknowledgments
組版の確認に使った。
```

```bunchou-references
1. Knuth, D. E. and Plass, M. F. Breaking paragraphs into lines. 1981.
```
```

Maps to dedicated collectors (same AST as today’s `.acknowledgment` / `.references`).

## Option B — Profile `authoring.sectionAliases`

```markdown
== 謝辞

組版の確認に使った。

== 参考文献

1. Knuth, …
```

Profile JSON:

```json
"authoring": {
  "sectionAliases": {
    "謝辞": "acknowledgments",
    "参考文献": "references",
    "付録": "appendix"
  }
}
```

Rule B5 fires before generic B6 `==` heading.

## Four-axis comparison

| Axis | A structural | B aliases |
| --- | --- | --- |
| Author burden (MD-ja) | Higher (new fence kinds) | Low (`##`→`==` familiar) |
| MD-ja convention | Unusual fences for 謝辞 | Matches IPSJ/JPS heading words |
| Parser complexity | Extra fence kinds + collectors | Alias table + shared K-rules |
| Repr migration cost | Rewrite sections to fences | Heading prefix change only |

## Recommendation (MD-ja persona)

**採用は B（profile 別名）を主とする。** 想定作者は YAML front と見出し記法に慣れた日本語 MD 執筆者であり、学会原稿では「謝辞」「参考文献」という**見出し語自体が規約**になっている。`== 謝辞` は v1 の `## 謝辞` に近く、fence を覚えさせない。パーサは v1 と同様に**閉じた別名表**だけを特別扱いし（B5）、意味は AST の `.acknowledgment` / `.references` に落とす。英語のみ原稿や将来の自動抽出には、任意で A の `` ```bunchou-acknowledgments `` を**別表現**として許容してよいが、repr と IPSJ サンプルは B で十分である。

## Product choices (optional)

| Topic | Default in spec |
| --- | --- |
| Alias set | Shipped per reference profile, not author-edited |
| Unknown `== Title` | Always `heading(2)` |
| Appendix | Include `付録` in alias table for repr |
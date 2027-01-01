# Tabular / Word 標準機能と Bunchou 対応表

一次資料: LaTeX2e `array` (`/usr/share/texmf-dist/tex/latex/tools/array.sty`)、`booktabs` / `multirow` / `longtable` / `tabularx` 各 `.sty` ヘッダと LPPL 説明、OOXML `w:tbl` / `w:tr` / `w:tc` / `w:tcPr`（ECMA-376 Part 1 clause 17.4.38 付近の表モデル）、現行 `Parser` パイプ表・`bunchou-table`、`Document.TableBlock`、`Typesetter` の `.table` 分岐。

Bunchou 列は 2025-12 実装。未記載の拡張は「なし」。

## 機能一覧

| 機能 | 出典 | Bunchou 記法（ベース→拡張） | Bunchou 配置（ベース→拡張） |
|------|------|---------------------------|---------------------------|
| 列の左・中央・右揃え | TeX 本体 (`l`/`c`/`r`)、Word 両方 | `columns:`、`|:---\|:\|---:\|` 区切り行 | セル幅内で左/中央/右 |
| 指定幅でのセル内折り返し | TeX `array` の `p{width}`、Word 両方 | `columns:` の `30mm` / `40pt` | `Breaker` で複行行高 |
| 横罫（行区切り） | TeX `\hline`、Word 両方 | 暗黙 `rules: rows`（フェンスで上書き可） | 行下 `PlacedRule` |
| 縦罫（列区切り） | TeX `\|` 列指定、Word 両方 | `rules: all` | 列境界の縦 `PlacedRule` |
| 部分横罫（`\cline`） | TeX 本体 | なし | なし（著者判断・今回なし） |
| 列方向セル結合 | TeX `\multicolumn`、Word `gridSpan` | セル先頭 `>N ` | 占有グリッド、幅は列和 |
| 行方向セル結合（複数行セル） | TeX パッケージ `multirow`、Word `vMerge` | セル先頭 `^N ` | 占有グリッド（上揃え） |
| キャプション | TeX `table` + `\caption`、Word 両方 | `bunchou-table` の `caption` / `caption-en` | 表の上（固定） |
| 段抜き（全幅）の表 | TeX `table*`、Word 列結合 | `span: true` | `figure` と同様の `spanFloor` |
| ページまたぎ＋ヘッダ繰返し | TeX `longtable`、Word 行見出しの繰返し | なし | なし（著者判断・今回なし） |
| 罫線スタイル（booktabs） | TeX パッケージ `booktabs` | なし | なし（著者判断・今回なし） |
| 表幅自動（`tabularx`） | TeX パッケージ `tabularx` | なし | なし（`*` 列で残り等分のみ） |
| 入れ子表 | Word 標準、TeX 本体に無し | なし | なし（著者判断・今回なし） |
| 等分列（現行） | 簡易 Markdown 表慣習 | パイプ行のみ | `colW / n` 等分 |
| ラベル・相互参照 | TeX `\label`、Word しおり | `id:` | `resolveRefs` で `表n` |

## 著者判断として残すもの（実装しない）

| 論点 | 選択肢 |
|------|--------|
| 「比較的標準」の範囲 | LaTeX 本体 `tabular` のみ / `booktabs`・`multirow` まで |
| ページまたぎ | `longtable` 相当を今回入れるか |
| 入れ子表 | Word のみの操作を入れるか |
| キャプション位置 | 上固定のまま / 上下選択 |

## 現行ベースライン（ユーザー記述の確認）

等分列、左揃え、行下横罫、折り返しなし、結合なし、段抜きなし。キャプションは `bunchou-table` で表の上。
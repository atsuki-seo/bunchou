# 表機能の試作判断（観測ベース）

参照 PDF: `.scratch/table-ref/reference-standard.pdf`（LaTeX `tabular` + `multirow` + HTML→LibreOffice の表）。Bunchou 試作: `examples/table-features.txt` → `output/table-features.pdf`。

## 分岐と推奨

| 論点 | 試作 | 推奨 | 根拠 |
|------|------|------|------|
| 列幅 | 等分 / `columns:` の `mm` / 内容幅 | **既定は等分（現行互換）**。`columns:` と GFM 区切り行で `l,c,r,Nmm` | LaTeX は `p{}` のみ折返し幅固定、Word も列幅指定が基本。等分はパイプ表の既存原稿と一致 |
| 長いセル | 溢れ / 折返し | **列幅が決まったら `Breaker` で折返し** | Word のセルと `p{width}` は幅内折返し。等分列も幅が決まるため同一処理 |
| 結合セル幅 | 列幅の和 | **和を採用** | `multicolumn` / OOXML `gridSpan` と同一 |
| 罫線の持ち方 | 表全体 / セル毎 | **表の `rules:` 列挙**（`rows` 既定、`all`/`frame`/`none`） | セル毎は Word でも冗長。部分横罫は今回なし |
| 原稿記法 | パイプ拡張 / `::: table` | **両方**。`columns:`・`rules:`・`span:` はフェンス、揃えは `|:---|`、結合は `>N`/`^N` | キャプション付き表はフェンス、インライン表はパイプのみ |

## 著者判断として残したもの

`docs/table-standard-matrix.md` のとおり。`booktabs` / `longtable` / 入れ子 / キャプション上下は未実装。
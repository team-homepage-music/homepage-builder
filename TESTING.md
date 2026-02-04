# Testing Notes / テストメモ

## Manual checklist (MVP)
1. Import  
   - アプリで `myteam.github.io` ルートフォルダを選択し、ワーキングコピーが作成されることを確認。  
   - `Pages` サイドバーに複数の `.html` が並ぶことを確認。
2. Edit & Save  
   - いずれかのページでブロックを追加し、`Save Page` を押下。  
   - ワーキングコピー内の該当 `.html` が更新され、プレビューがリロードされることを確認。
3. Preview  
   - プレビューで Mobile / Tablet / Desktop を切り替え、レイアウトが切替ることを確認。  
   - `assets/style.css` が適用され、画像が表示されることを確認。
4. Sync-back  
   - `Sync` を押下し、元フォルダにファイルが書き戻ることを確認（既存ファイルが上書きされる点に注意）。

## Serialization spot-check
- RawHTML ブロックのみでも保存・再読込で内容が保持されることを確認（元の `<head>` が欠落しない）。
- `HeroImage` ブロックに画像パスを指定し、保存後に HTML に `<img src=\"...\">` が生成されることを確認。

## Known gaps / 今後の課題
- 自動テスト（ユニット／UI）は未整備。  
- 差分プレビューと上書き確認ダイアログの拡充が今後の候補。

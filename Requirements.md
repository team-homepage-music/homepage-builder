# Homepage Builder (macOS SwiftUI) — Requirements / 要件

## Overview / 概要
- Build a macOS 15+ SwiftUI app (Xcode 26.2) that edits static sites in a block/form (WYSIWYG-like) UI, with live preview and responsive breakpoints.  
  macOS 15 以上・Xcode 26.2 環境で、ブロック／フォーム型（WYSIWYG 近似）の編集とライブプレビュー・レスポンシブ切替を備えた静的サイト編集アプリを作る。
- Primary target site: `/Users/yoshida/Documents/02_Project/git_Local/myteam.github.io` (static HTML/CSS, assets folder). Users work on a cloned copy inside the app, then push changes back to the original folder.  
  対象サイトは上記パスの静的サイト。アプリ内で複製したワーキングコピーを編集し、元フォルダへ書き戻す。
- Local-only workflow; no hosting or Git push from the app.  
  ローカル完結。ホスティングや Git push は行わない。

## Users & Goals / 想定ユーザーと目的
- Solo site owner who wants to update text, navigation, hero images, and subpages without hand-editing HTML.  
  HTML 手編集なしでテキストやナビ、ヒーロー画像、各ページを更新したい個人運用者。
- Goals: quick edits, safe preview before publishing, keep existing CSS/design intact.  
  目的は迅速な更新、公開前の安全なプレビュー、既存デザイン／CSS を崩さないこと。

## Scope (MVP) / 対象範囲
1) Project import/copy, page list, and per-page editing using predefined blocks and a fallback Raw HTML block.  
   プロジェクト取り込みと複製、ページ一覧、ブロック編集（定義済みブロック＋Raw HTML の後退策）。
2) Live preview with auto-reload and viewport presets (mobile / tablet / desktop).  
   自動リロード付きライブプレビューとビュー幅プリセット（モバイル／タブレット／デスクトップ）。
3) Write-back action to sync the working copy to the original folder.  
   ワーキングコピーから元フォルダへの書き戻しアクション。
4) Works offline; no asset optimization pipeline.  
   オフラインで完結。アセット最適化パイプラインは持たない。

## Non-Goals / 非対象
- No deployment (GitHub Pages push, FTP, etc.).  
  デプロイ機能なし。
- No automatic image compression or CDN handling.  
  画像圧縮・CDN などの最適化なし。
- No multi-user collaboration or real-time editing.  
  マルチユーザー／リアルタイム編集なし。

## Target Environment / 対応環境
- macOS 15+; Xcode 26.2; SwiftUI + Combine + WebKit.  
  macOS 15 以上・Xcode 26.2・主要技術は SwiftUI / Combine / WebKit。
- Sandboxed app is acceptable; file access via Security-scoped bookmarks for chosen project root.  
  サンドボックス想定。選択したプロジェクトルートへのアクセスは Security-scoped bookmark を利用。

## Project Model / プロジェクトモデル
- Each “Project” stores: original path (bookmark), working copy path, metadata (site title, default page), and per-page block JSON.  
  プロジェクトは元パス（ブックマーク）、ワーキングコピーのパス、メタデータ（サイトタイトル・デフォルトページ）、ページ別ブロック JSON を保持。
- Working copy root (per project): `~/Library/Application Support/homepage-builder/<project-id>/working/`.  
  ワーキングコピーは上記配下に保存。
- Backups: on first import, zip the original site into `backup/initial-import.zip` in the project folder.  
  初回インポート時に元サイトを zip でバックアップ。

## Import & Sync / 取り込みと同期
- Select a folder containing `index.html`; app copies all files into the working directory (preserve structure, symlinks ignored).  
  `index.html` を含むフォルダを指定し、構造を保ったままワーキングコピーへ複製（シンボリックリンクは無視）。
- Detect pages: any `.html` at root (e.g., `index.html`, `profile.html`, `music-work-1.html`, etc.).  
  ルート直下の `.html` をページとして認識。
- Re-import action: refresh working copy from source while keeping block JSON only for unchanged files; warn on overwriting local edits.  
  再インポート時は変更なしのページのブロック JSON を保持しつつ更新し、上書き警告を表示。
- Publish/Sync action: copy working copy back to the source folder (overwrite existing files). Show diff summary (file list) before confirming.  
  書き戻し時に上書き対象ファイルのリストを提示し、確認後に同期。

## Editing Model (Blocks) / 編集モデル
- Page is represented as an ordered list of blocks; each block maps to a segment in HTML.  
  ページはブロックの順序リストとして表現し、各ブロックが HTML の一部分に対応。
- Supported block types (tailored to current site):  
  サポートするブロック（現行サイトに合わせた初期セット）:
  - `GlobalHeader`: brand text + nav items (supports submenu groups like Music/Art). Writes to shared snippet injected into each page.  
    ブランドとナビ（サブメニュー対応）を共通スニペットとして全ページに挿入。
  - `HeroImage`: full-width image + alt text + optional caption.  
    全幅画像、代替テキスト、キャプション。
  - `SectionText`: rich text/markdown converted to HTML paragraphs/divs.  
    Markdown 風リッチテキストを段落に変換。
  - `GalleryGrid`: list of images with captions/links (for Works pages).  
    画像＋キャプション＋リンクのギャラリー。
  - `ListWithLinks`: simple list of label + href pairs (for Papers/Patents/Others).  
    ラベルとリンクのリスト。
  - `ScheduleList`: date + description rows (for schedule.html).  
    日付と説明の行リスト。
  - `AudioEmbed`: URL to audio platform or local media (for listen.html).  
    音源埋め込み。
  - `RawHTML`: fallback editable code area for unsupported fragments; preserved verbatim.  
    非対応部分の退避用。生 HTML をそのまま保持。
- Block storage: JSON per page (`.page.json`) alongside working copy for fast load; regenerate HTML on save.  
  各ページに対応する `.page.json` をワーキングコピー隣に保存し、保存時に HTML を再生成。
- Unknown HTML segments during import become `RawHTML` blocks; user can later convert to supported blocks via “Convert block” action.  
  インポート時に未知の構造は RawHTML ブロック化し、後から変換可能。

## Editing UI (SwiftUI) / 編集UI
- Layout: left sidebar = page list; center = block list with inline previews; right = properties panel (form fields). Toggleable two-pane mode (editor + preview) or full preview.  
  左サイドバーにページ一覧、中央にブロックとインラインプレビュー、右にプロパティパネル。編集＋プレビューの二分割／全画面プレビューを切替。
- Block operations: add (from palette), duplicate, delete, reorder (drag handle), edit fields via forms; inline text editor for rich text (markdown flavor limited to bold/italic/links/lists).  
  ブロック追加・複製・削除・並べ替え、フォーム編集、簡易リッチテキスト編集。
- Global header editor: dedicated screen to manage nav items, submenu items, and brand label; apply to all pages when saved.  
  グローバルヘッダー専用画面でナビとブランドを編集し、全ページへ反映。
- Assets: image picker limited to project working copy; “Import image” copies into `assets/images/` with a safe filename; no auto-resize.  
  画像はプロジェクト内から選択し、インポート時に `assets/images/` へ安全なファイル名でコピー（リサイズなし）。
- Undo/redo within the session; autosave block data to JSON on edit.  
  セッション内の Undo/Redo、編集ごとに JSON へ自動保存。

## Preview / プレビュー
- Uses WKWebView loading `file://` or a lightweight local HTTP server rooted at the working copy (preferred for relative paths).  
  WKWebView で `file://` またはローカル HTTP サーバ経由で表示（相対パス安定のためサーバ優先）。
- Auto-reload when a page’s HTML regenerates; manual refresh button as fallback.  
  HTML 再生成時に自動リロード、手動リロードも用意。
- Responsive presets: 375x812 (mobile), 820x1180 (tablet), 1280x800 (desktop). Zoom slider 50–125%.  
  端末プリセットとズームスライダーを提供。
- Open-in-browser button opens the working copy page in default browser.  
  デフォルトブラウザで開くボタン。

## HTML/CSS Generation Rules / 生成ルール
- Preserve existing `assets/style.css` and linked assets; do not rewrite CSS.  
  既存 CSS・アセットはそのまま利用し、再生成しない。
- Keep document head metadata (charset, viewport, description, title). Allow editing `title` and `meta description` via page settings.  
  head 内メタ情報を保持し、タイトルと description はページ設定で編集可能に。
- Inject global header/footer into each generated page; keep original footer text unless changed in settings.  
  ヘッダー／フッターは共通スニペットとして挿入。フッター文言は設定変更がない限り維持。
- Respect relative paths; do not flatten directories.  
  相対パスを尊重し、ディレクトリ構造を崩さない。

## Safety & UX / 安全性と体験
- On first sync-back, prompt confirmation with list of files that will be overwritten.  
  初回書き戻し時に上書き対象の確認ダイアログを表示。
- If sync fails, keep a rollback zip of the working copy state.  
  同期失敗時にロールバック用 zip を保持。
- Show warning badge when a page contains RawHTML blocks (to remind of manual review).  
  RawHTML ブロックを含むページに警告バッジを表示。
- Localized UI strings: Japanese first; English fallback.  
  UI 文言は日本語優先・英語フォールバック。

## File Watching / ファイル監視
- Watch working copy for external edits (e.g., manual CSS tweaks). If a file changes outside the app, prompt to re-import or ignore.  
  ワーキングコピーの外部変更を監視し、検出時に再インポートか無視を促す。

## Dependencies (planned) / 依存予定
- `SwiftSoup` for HTML parsing/serialization.  
  HTML パースと出力。
- `ZIPFoundation` for backup archives.  
  バックアップ作成。
- `WebKit` for preview; `Combine` for state + file watching; `UniformTypeIdentifiers` for imports.  
  プレビューと状態管理、ファイルタイプ識別。

## Testing / テスト
- Unit tests for block ↔ HTML serialization (round-trip per block type).  
  ブロックと HTML の往復テスト。
- Integration test: import sample site, edit hero text, regenerate HTML, ensure nav links preserved.  
  サンプルサイトの編集・再生成でナビ保持を確認する結合テスト。
- Manual checklist: live preview reload, viewport switching, sync-back overwrite confirmation.  
  プレビュー自動更新、ビュー幅切替、書き戻し確認の手動チェック。

## Future (post-MVP) / 今後
- Git status surface (read-only) to show changed files before sync.  
  同期前に変更ファイルを示す Git ステータス表示（閲覧のみ）。
- Theming helper to adjust a small set of CSS custom properties with preview.  
  CSS カスタムプロパティを少数調整するテーマヘルパー。
- Template gallery for creating new pages from predefined block sets.  
  テンプレートギャラリーで新規ページを生成。

# Homepage Builder (macOS SwiftUI) — Requirements

## Overview
- Build a macOS 15+ SwiftUI app (Xcode 26.2) that edits static sites in a block/form (WYSIWYG-like) UI, with live preview and responsive breakpoints.
- Primary target site: `/Users/yoshida/Documents/02_Project/git_Local/myteam.github.io` (static HTML/CSS, assets folder). Users work on a cloned copy inside the app, then push changes back to the original folder.
- Local-only workflow; no hosting or Git push from the app.

## Users & Goals
- Solo site owner who wants to update text, navigation, hero images, and subpages without hand-editing HTML.
- Goals: quick edits, safe preview before publishing, keep existing CSS/design intact.

## Scope (MVP)
1) Project import/copy, page list, and per-page editing using predefined blocks and a fallback Raw HTML block.
2) Live preview with auto-reload and viewport presets (mobile / tablet / desktop).
3) Write-back action to sync the working copy to the original folder.
4) Works offline; no asset optimization pipeline.

## Non-Goals
- No deployment (GitHub Pages push, FTP, etc.).
- No automatic image compression or CDN handling.
- No multi-user collaboration or real-time editing.

## Target Environment
- macOS 15+; Xcode 26.2; SwiftUI + Combine + WebKit.
- Sandboxed app is acceptable; file access via Security-scoped bookmarks for chosen project root.

## Project Model
- Each “Project” stores: original path (bookmark), working copy path, metadata (site title, default page), and per-page block JSON.
- Working copy root (per project): `~/Library/Application Support/homepage-builder/<project-id>/working/`.
- Backups: on first import, zip the original site into `backup/initial-import.zip` in the project folder.

## Import & Sync
- Select a folder containing `index.html`; app copies all files into the working directory (preserve structure, symlinks ignored).
- Detect pages: any `.html` at root (e.g., `index.html`, `profile.html`, `music-work-1.html`, etc.).
- Re-import action: refresh working copy from source while keeping block JSON only for unchanged files; warn on overwriting local edits.
- Publish/Sync action: copy working copy back to the source folder (overwrite existing files). Show diff summary (file list) before confirming.

## Editing Model (Blocks)
- Page is represented as an ordered list of blocks; each block maps to a segment in HTML.
- Supported block types (tailored to current site):
  - `GlobalHeader`: brand text + nav items (supports submenu groups like Music/Art). Writes to shared snippet injected into each page.
  - `HeroImage`: full-width image + alt text + optional caption.
  - `SectionText`: rich text/markdown converted to HTML paragraphs/divs.
  - `GalleryGrid`: list of images with captions/links (for Works pages).
  - `ListWithLinks`: simple list of label + href pairs (for Papers/Patents/Others).
  - `ScheduleList`: date + description rows (for schedule.html).
  - `AudioEmbed`: URL to audio platform or local media (for listen.html).
  - `RawHTML`: fallback editable code area for unsupported fragments; preserved verbatim.
- Block storage: JSON per page (`.page.json`) alongside working copy for fast load; regenerate HTML on save.
- Unknown HTML segments during import become `RawHTML` blocks; user can later convert to supported blocks via “Convert block” action.

## Editing UI (SwiftUI)
- Layout: left sidebar = page list; center = block list with inline previews; right = properties panel (form fields). Toggleable two-pane mode (editor + preview) or full preview.
- Block operations: add (from palette), duplicate, delete, reorder (drag handle), edit fields via forms; inline text editor for rich text (markdown flavor limited to bold/italic/links/lists).
- Global header editor: dedicated screen to manage nav items, submenu items, and brand label; apply to all pages when saved.
- Assets: image picker limited to project working copy; “Import image” copies into `assets/images/` with a safe filename; no auto-resize.
- Undo/redo within the session; autosave block data to JSON on edit.

## Preview
- Uses WKWebView loading `file://` or a lightweight local HTTP server rooted at the working copy (preferred for relative paths).
- Auto-reload when a page’s HTML regenerates; manual refresh button as fallback.
- Responsive presets: 375x812 (mobile), 820x1180 (tablet), 1280x800 (desktop). Zoom slider 50–125%.
- Open-in-browser button opens the working copy page in default browser.

## HTML/CSS Generation Rules
- Preserve existing `assets/style.css` and linked assets; do not rewrite CSS.
- Keep document head metadata (charset, viewport, description, title). Allow editing `title` and `meta description` via page settings.
- Inject global header/footer into each generated page; keep original footer text unless changed in settings.
- Respect relative paths; do not flatten directories.

## Safety & UX
- On first sync-back, prompt confirmation with list of files that will be overwritten.
- If sync fails, keep a rollback zip of the working copy state.
- Show warning badge when a page contains RawHTML blocks (to remind of manual review).
- Localized UI strings: Japanese first; English fallback.

## File Watching
- Watch working copy for external edits (e.g., manual CSS tweaks). If a file changes outside the app, prompt to re-import or ignore.

## Dependencies (planned)
- `SwiftSoup` for HTML parsing/serialization.
- `ZIPFoundation` for backup archives.
- `WebKit` for preview; `Combine` for state + file watching; `UniformTypeIdentifiers` for imports.

## Testing
- Unit tests for block ↔ HTML serialization (round-trip per block type).
- Integration test: import sample site, edit hero text, regenerate HTML, ensure nav links preserved.
- Manual checklist: live preview reload, viewport switching, sync-back overwrite confirmation.

## Future (post-MVP)
- Git status surface (read-only) to show changed files before sync.
- Theming helper to adjust a small set of CSS custom properties with preview.
- Template gallery for creating new pages from predefined block sets.

import SwiftUI
import WebKit

// MARK: - Models

enum Viewport: String, CaseIterable, Identifiable {
    case mobile = "Mobile"
    case tablet = "Tablet"
    case desktop = "Desktop"

    var id: String { rawValue }

    var size: CGSize {
        switch self {
        case .mobile: return CGSize(width: 375, height: 812)
        case .tablet: return CGSize(width: 820, height: 1180)
        case .desktop: return CGSize(width: 1280, height: 800)
        }
    }
}

struct SitePage: Identifiable {
    let id: UUID
    var title: String
    var filename: String
    var blocks: [Block]
}

struct Block: Identifiable {
    enum Kind: String, CaseIterable {
        case globalHeader = "GlobalHeader"
        case heroImage = "HeroImage"
        case sectionText = "SectionText"
        case galleryGrid = "GalleryGrid"
        case listWithLinks = "ListWithLinks"
        case scheduleList = "ScheduleList"
        case audioEmbed = "AudioEmbed"
        case rawHTML = "RawHTML"
    }

    let id: UUID
    var kind: Kind
    var title: String
    var content: String
}

struct SiteProject {
    var name: String
    var pages: [SitePage]

    static var mock: SiteProject {
        SiteProject(
            name: "myteam.github.io",
            pages: [
                SitePage(
                    id: UUID(),
                    title: "Home",
                    filename: "index.html",
                    blocks: [
                        Block(id: UUID(), kind: .globalHeader, title: "Header", content: "TODA / nav links"),
                        Block(id: UUID(), kind: .heroImage, title: "Hero", content: "assets/images/top_profile.jpg"),
                        Block(id: UUID(), kind: .sectionText, title: "Intro", content: "夜のクラブライティングを意識したポートフォリオ。")
                    ]
                ),
                SitePage(
                    id: UUID(),
                    title: "Profile",
                    filename: "profile.html",
                    blocks: [
                        Block(id: UUID(), kind: .sectionText, title: "Profile", content: "アーティスト戸田のプロフィール。")
                    ]
                ),
                SitePage(
                    id: UUID(),
                    title: "Listen",
                    filename: "listen.html",
                    blocks: [
                        Block(id: UUID(), kind: .audioEmbed, title: "Audio", content: "https://example.com/track"),
                        Block(id: UUID(), kind: .sectionText, title: "Notes", content: "最新音源の試聴リンク。")
                    ]
                )
            ]
        )
    }
}

// MARK: - Views

struct ContentView: View {
    @State private var project: SiteProject = .mock
    @State private var selectedPageID: SitePage.ID?
    @State private var selectedBlockID: Block.ID?
    @State private var viewport: Viewport = .desktop

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            editorArea
        }
        .navigationSplitViewColumnWidth(min: 200, ideal: 240)
        .onAppear {
            selectedPageID = project.pages.first?.id
        }
    }

    // MARK: Sidebar

    private var sidebar: some View {
        List(selection: $selectedPageID) {
            Section("Pages") {
                ForEach(project.pages) { page in
                    Text(page.title)
                        .tag(page.id)
                        .contextMenu {
                            Button("Duplicate") { duplicate(page) }
                        }
                }
            }
        }
        .listStyle(.sidebar)
        .toolbar {
            ToolbarItemGroup {
                Button {
                    importProject()
                } label: {
                    Label("Import", systemImage: "folder.badge.plus")
                }
                Button {
                    syncBack()
                } label: {
                    Label("Sync", systemImage: "arrow.up.arrow.down.square")
                }
            }
        }
    }

    // MARK: Editor + Preview

    private var editorArea: some View {
        HSplitView {
            blockList
                .frame(minWidth: 260, idealWidth: 320)
            blockInspector
                .frame(minWidth: 260, idealWidth: 320)
            previewPane
                .frame(minWidth: 360, idealWidth: 520)
        }
    }

    private var blockList: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Blocks")
                    .font(.headline)
                Spacer()
                Menu {
                    ForEach(Block.Kind.allCases, id: \.self) { kind in
                        Button(kind.rawValue) { addBlock(kind) }
                    }
                } label: {
                    Label("Add", systemImage: "plus")
                }
            }
            Divider()
            List(selection: $selectedBlockID) {
                ForEach(selectedPage?.blocks ?? []) { block in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(block.title).bold()
                        Text(block.kind.rawValue)
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(block.content)
                            .font(.caption)
                            .lineLimit(2)
                            .foregroundColor(.secondary)
                    }
                    .tag(block.id)
                }
                .onDelete(perform: deleteBlocks)
            }
            .listStyle(.inset)
        }
        .padding()
    }

    private var blockInspector: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Properties")
                .font(.headline)
            if let block = selectedBlock {
                Form {
                    TextField("Title", text: binding(for: \.title, in: block))
                    TextField("Content", text: binding(for: \.content, in: block), axis: .vertical)
                        .lineLimit(3, reservesSpace: true)
                    Picker("Type", selection: binding(for: \.kind, in: block)) {
                        ForEach(Block.Kind.allCases, id: \.self) { kind in
                            Text(kind.rawValue).tag(kind)
                        }
                    }
                }
            } else {
                Text("Select a block to edit")
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding()
    }

    private var previewPane: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Preview")
                    .font(.headline)
                Spacer()
                Picker("Viewport", selection: $viewport) {
                    ForEach(Viewport.allCases) { v in
                        Text(v.rawValue).tag(v)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 260)
            }
            Divider()
            if let html = renderedHTML(for: selectedPage) {
                HTMLPreview(html: html, viewport: viewport)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(.secondary.opacity(0.2)))
            } else {
                Text("Select a page to preview")
                    .foregroundColor(.secondary)
            }
        }
        .padding()
    }

    // MARK: Helpers

    private var selectedPageIndex: Int? {
        project.pages.firstIndex { $0.id == selectedPageID }
    }

    private var selectedPage: SitePage? {
        guard let index = selectedPageIndex else { return nil }
        return project.pages[index]
    }

    private var selectedBlockIndex: Int? {
        guard let pageIndex = selectedPageIndex, let blockID = selectedBlockID else { return nil }
        return project.pages[pageIndex].blocks.firstIndex { $0.id == blockID }
    }

    private var selectedBlock: Block? {
        guard let pageIndex = selectedPageIndex, let blockIndex = selectedBlockIndex else { return nil }
        return project.pages[pageIndex].blocks[blockIndex]
    }

    private func duplicate(_ page: SitePage) {
        guard let index = project.pages.firstIndex(where: { $0.id == page.id }) else { return }
        var copy = page
        copy.id = UUID()
        copy.filename = "copy-\(page.filename)"
        copy.blocks = page.blocks.map { Block(id: UUID(), kind: $0.kind, title: $0.title, content: $0.content) }
        project.pages.insert(copy, at: index + 1)
    }

    private func addBlock(_ kind: Block.Kind) {
        guard let pageIndex = selectedPageIndex else { return }
        let newBlock = Block(id: UUID(), kind: kind, title: kind.rawValue, content: "New content")
        project.pages[pageIndex].blocks.append(newBlock)
        selectedBlockID = newBlock.id
    }

    private func deleteBlocks(at offsets: IndexSet) {
        guard let pageIndex = selectedPageIndex else { return }
        project.pages[pageIndex].blocks.remove(atOffsets: offsets)
        selectedBlockID = project.pages[pageIndex].blocks.last?.id
    }

    private func binding<T>(for keyPath: WritableKeyPath<Block, T>, in block: Block) -> Binding<T> {
        Binding(
            get: {
                guard let pageIndex = selectedPageIndex,
                      let blockIndex = selectedBlockIndex else { return block[keyPath: keyPath] }
                return project.pages[pageIndex].blocks[blockIndex][keyPath: keyPath]
            },
            set: { newValue in
                guard let pageIndex = selectedPageIndex,
                      let blockIndex = selectedBlockIndex else { return }
                project.pages[pageIndex].blocks[blockIndex][keyPath: keyPath] = newValue
            }
        )
    }

    private func renderedHTML(for page: SitePage?) -> String? {
        guard let page else { return nil }
        let body = page.blocks.map { block in
            switch block.kind {
            case .globalHeader:
                return "<header><nav>\(block.content)</nav></header>"
            case .heroImage:
                return "<section><img src=\"\(block.content)\" alt=\"\"></section>"
            case .sectionText:
                return "<section><p>\(block.content)</p></section>"
            case .galleryGrid:
                return "<section><div class=\"gallery\">\(block.content)</div></section>"
            case .listWithLinks:
                return "<ul>\(block.content)</ul>"
            case .scheduleList:
                return "<section><ul class=\"schedule\">\(block.content)</ul></section>"
            case .audioEmbed:
                return "<section><audio controls src=\"\(block.content)\"></audio></section>"
            case .rawHTML:
                return block.content
            }
        }.joined(separator: "\n")

        return """
        <!DOCTYPE html>
        <html lang=\"ja\">
        <head>
          <meta charset=\"utf-8\">
          <meta name=\"viewport\" content=\"width=device-width, initial-scale=1.0\">
          <title>\(page.title)</title>
          <link rel=\"stylesheet\" href=\"assets/style.css\">
        </head>
        <body class=\"site\">
          \(body)
        </body>
        </html>
        """
    }

    // Placeholder actions until file operations are implemented.
    private func importProject() {}
    private func syncBack() {}
}

// MARK: - Preview WebView

struct HTMLPreview: NSViewRepresentable {
    let html: String
    let viewport: Viewport

    func makeNSView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.setValue(false, forKey: "drawsBackground")
        webView.configuration.preferences.setValue(true, forKey: "developerExtrasEnabled")
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        nsView.setFrameSize(viewport.size)
        nsView.loadHTMLString(html, baseURL: nil)
    }
}

#Preview {
    ContentView()
        .frame(width: 1200, height: 700)
}

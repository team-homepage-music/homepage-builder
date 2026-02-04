import SwiftUI
import WebKit
import AppKit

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

struct Block: Identifiable, Codable {
    enum Kind: String, CaseIterable, Codable {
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

struct SitePage: Identifiable, Codable {
    let id: UUID
    var title: String
    var filename: String
    var headHTML: String
    var blocks: [Block]
}

struct SiteProject: Codable {
    var id: UUID
    var name: String
    var originalPath: String
    var workingPath: String
    var pages: [SitePage]
}

// MARK: - File helpers

final class ProjectIO {
    static let shared = ProjectIO()
    private let fm = FileManager.default

    private func appSupport() throws -> URL {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let target = base.appendingPathComponent("homepage-builder", isDirectory: true)
        if !fm.fileExists(atPath: target.path) {
            try fm.createDirectory(at: target, withIntermediateDirectories: true)
        }
        return target
    }

    func chooseProjectFolder() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Import"
        return panel.runModal() == .OK ? panel.url : nil
    }

    func importProject(from source: URL) throws -> SiteProject {
        guard fm.fileExists(atPath: source.appendingPathComponent("index.html").path) else {
            throw NSError(domain: "Import", code: 1, userInfo: [NSLocalizedDescriptionKey: "index.html が見つかりません"])
        }

        let projectID = UUID()
        let projectName = source.lastPathComponent
        let base = try appSupport()
        let projectDir = base.appendingPathComponent(projectID.uuidString, isDirectory: true)
        let working = projectDir.appendingPathComponent("working", isDirectory: true)
        let backup = projectDir.appendingPathComponent("backup", isDirectory: true)

        if fm.fileExists(atPath: projectDir.path) {
            try fm.removeItem(at: projectDir)
        }
        try fm.createDirectory(at: projectDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: backup, withIntermediateDirectories: true)

        // Copy the site into working (dest must not exist)
        try fm.copyItem(at: source, to: working)

        let backupCopy = backup.appendingPathComponent("initial-import", isDirectory: true)
        if fm.fileExists(atPath: backupCopy.path) {
            try fm.removeItem(at: backupCopy)
        }
        try fm.copyItem(at: source, to: backupCopy)

        let pages = try parsePages(at: working)
        let project = SiteProject(id: projectID, name: projectName, originalPath: source.path, workingPath: working.path, pages: pages)
        try persist(project, at: projectDir)
        return project
    }

    func reloadProject(from directory: URL) throws -> SiteProject {
        let projectURL = directory.appendingPathComponent("project.json")
        let data = try Data(contentsOf: projectURL)
        var project = try JSONDecoder().decode(SiteProject.self, from: data)
        // Refresh pages from existing JSON or HTML files
        let working = URL(fileURLWithPath: project.workingPath)
        project.pages = try parsePages(at: working)
        try persist(project, at: directory)
        return project
    }

    private func persist(_ project: SiteProject, at projectDir: URL) throws {
        let data = try JSONEncoder().encode(project)
        try data.write(to: projectDir.appendingPathComponent("project.json"), options: .atomic)
        for page in project.pages {
            let jsonURL = URL(fileURLWithPath: project.workingPath).appendingPathComponent(page.filename + ".page.json")
            let data = try JSONEncoder().encode(page)
            try data.write(to: jsonURL, options: .atomic)
        }
    }

    private func parsePages(at working: URL) throws -> [SitePage] {
        let contents = try fm.contentsOfDirectory(at: working, includingPropertiesForKeys: nil)
        let htmls = contents.filter { $0.pathExtension.lowercased() == "html" }
        return try htmls.map { url in
            if let page = try? loadPageJSON(for: url) {
                return page
            }
            return try parseHTML(at: url)
        }.sorted { $0.filename < $1.filename }
    }

    private func loadPageJSON(for htmlURL: URL) throws -> SitePage {
        let jsonURL = htmlURL.appendingPathExtension("page.json")
        let data = try Data(contentsOf: jsonURL)
        return try JSONDecoder().decode(SitePage.self, from: data)
    }

    private func parseHTML(at url: URL) throws -> SitePage {
        let html = try String(contentsOf: url, encoding: .utf8)
        let headHTML = html.segment(startingWith: "<head", endingWith: "</head>") ?? "<head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width, initial-scale=1.0\"></head>"
        let title = html.slice(between: "<title>", and: "</title>") ?? url.lastPathComponent
        let bodySegment = html.segment(startingWith: "<body", endingWith: "</body>") ?? ""
        let bodyContent = bodySegment.slice(after: ">")?.replacingOccurrences(of: "</body>", with: "") ?? bodySegment
        let block = Block(id: UUID(), kind: .rawHTML, title: "Imported", content: bodyContent.trimmed())
        return SitePage(id: UUID(), title: title, filename: url.lastPathComponent, headHTML: headHTML, blocks: [block])
    }

    func save(page: SitePage, in project: SiteProject) throws {
        var updatedPage = page
        if updatedPage.title.isEmpty {
            updatedPage.title = page.filename
        }
        let working = URL(fileURLWithPath: project.workingPath)
        let htmlURL = working.appendingPathComponent(page.filename)
        let bodyHTML = renderBody(blocks: page.blocks)
        let html = """
        <!DOCTYPE html>
        <html lang="ja">
        \(page.headHTML)
        <body class="site">
        \(bodyHTML)
        </body>
        </html>
        """
        try html.write(to: htmlURL, atomically: true, encoding: .utf8)
        let jsonURL = htmlURL.appendingPathExtension("page.json")
        let data = try JSONEncoder().encode(updatedPage)
        try data.write(to: jsonURL, options: .atomic)
    }

    func syncBack(project: SiteProject) throws {
        let src = URL(fileURLWithPath: project.workingPath)
        let dst = URL(fileURLWithPath: project.originalPath)
        let items = try fm.contentsOfDirectory(at: src, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        for item in items {
            let target = dst.appendingPathComponent(item.lastPathComponent)
            if fm.fileExists(atPath: target.path) {
                try fm.removeItem(at: target)
            }
            try fm.copyItem(at: item, to: target)
        }
    }

    func renderBody(blocks: [Block]) -> String {
        blocks.map { block in
            switch block.kind {
            case .globalHeader:
                return "<header class=\"global-header\">\(block.content)</header>"
            case .heroImage:
                return "<section class=\"hero\"><img src=\"\(block.content)\" alt=\"\"></section>"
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
    }
}

private extension String {
    func slice(between start: String, and end: String) -> String? {
        guard let startRange = range(of: start, options: .caseInsensitive) else { return nil }
        guard let endRange = range(of: end, options: .caseInsensitive, range: startRange.upperBound..<endIndex) else { return nil }
        return String(self[startRange.lowerBound..<endRange.upperBound])
    }

    func slice(after delimiter: String) -> String? {
        guard let range = range(of: delimiter, options: .caseInsensitive) else { return nil }
        let tail = range.upperBound
        return String(self[tail..<endIndex])
    }

    func segment(startingWith start: String, endingWith end: String) -> String? {
        guard let startRange = range(of: start, options: .caseInsensitive),
              let endRange = range(of: end, options: .caseInsensitive, range: startRange.lowerBound..<endIndex) else { return nil }
        return String(self[startRange.lowerBound..<endRange.upperBound])
    }

    func trimmed() -> String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Views

struct ContentView: View {
    @State private var project: SiteProject?
    @State private var selectedPageID: SitePage.ID?
    @State private var selectedBlockID: Block.ID?
    @State private var viewport: Viewport = .desktop
    @State private var status: String = "No project loaded"
    @State private var reloadToken: UUID = UUID()

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            editorArea
        }
        .navigationSplitViewColumnWidth(min: 200, ideal: 240)
        .overlay(alignment: .bottomLeading) {
            statusBar
        }
        .onChange(of: selectedPageID) { _ in
            selectedBlockID = nil
        }
    }

    // MARK: Sidebar

    private var sidebar: some View {
        List(selection: $selectedPageID) {
            Section("Pages") {
                if let pages = project?.pages {
                    ForEach(pages) { page in
                        Text(page.title)
                            .tag(page.id)
                            .contextMenu {
                                Button("Duplicate") { duplicate(page) }
                            }
                    }
                } else {
                    Text("Import a project")
                        .foregroundColor(.secondary)
                }
            }
        }
        .listStyle(.sidebar)
        .toolbar {
            ToolbarItemGroup {
                Button {
                    Task { await handleImport() }
                } label: {
                    Label("Import", systemImage: "folder.badge.plus")
                }
                .help("Select site folder with index.html")

                Button {
                    handleSync()
                } label: {
                    Label("Sync", systemImage: "arrow.up.arrow.down.square")
                }
                .help("Write working copy back to original")
                .disabled(project == nil)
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
                .disabled(selectedPage == nil)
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
            HStack {
                Button("Save Page") { saveSelectedPage() }
                    .disabled(selectedPage == nil)
                Spacer()
            }
        }
        .padding()
    }

    private var blockInspector: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Properties")
                .font(.headline)
            if var block = selectedBlock {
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
                HTMLPreview(html: html,
                            fileURL: selectedPageURL,
                            viewport: viewport,
                            reloadToken: reloadToken,
                            baseURL: projectBaseURL,
                            status: $status)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(.secondary.opacity(0.2)))
            } else {
                Text("Select a page to preview")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var statusBar: some View {
        Text(status)
            .font(.footnote)
            .padding(8)
            .background(.thinMaterial)
            .cornerRadius(8)
            .padding()
    }

    // MARK: Helpers

    private var selectedPageIndex: Int? {
        guard let project else { return nil }
        return project.pages.firstIndex { $0.id == selectedPageID }
    }

    private var selectedPage: SitePage? {
        guard let project, let index = selectedPageIndex else { return nil }
        return project.pages[index]
    }

    private var selectedBlockIndex: Int? {
        guard let pageIndex = selectedPageIndex, let blockID = selectedBlockID, let project else { return nil }
        return project.pages[pageIndex].blocks.firstIndex { $0.id == blockID }
    }

    private var selectedBlock: Block? {
        guard let project, let pageIndex = selectedPageIndex, let blockIndex = selectedBlockIndex else { return nil }
        return project.pages[pageIndex].blocks[blockIndex]
    }

    private var projectBaseURL: URL? {
        guard let project else { return nil }
        return URL(fileURLWithPath: project.workingPath)
    }

    private var selectedPageURL: URL? {
        guard let project, let page = selectedPage else { return nil }
        return URL(fileURLWithPath: project.workingPath).appendingPathComponent(page.filename)
    }

    private func duplicate(_ page: SitePage) {
        guard var project else { return }
        guard let index = project.pages.firstIndex(where: { $0.id == page.id }) else { return }
        let copyBlocks = page.blocks.map { Block(id: UUID(), kind: $0.kind, title: $0.title, content: $0.content) }
        let copyPage = SitePage(
            id: UUID(),
            title: "\(page.title) Copy",
            filename: "copy-\(page.filename)",
            headHTML: page.headHTML,
            blocks: copyBlocks
        )
        project.pages.insert(copyPage, at: index + 1)
        self.project = project
    }

    private func addBlock(_ kind: Block.Kind) {
        guard var project, let pageIndex = selectedPageIndex else { return }
        let newBlock = Block(id: UUID(), kind: kind, title: kind.rawValue, content: "New content")
        project.pages[pageIndex].blocks.append(newBlock)
        self.project = project
        selectedBlockID = newBlock.id
    }

    private func deleteBlocks(at offsets: IndexSet) {
        guard var project, let pageIndex = selectedPageIndex else { return }
        project.pages[pageIndex].blocks.remove(atOffsets: offsets)
        selectedBlockID = project.pages[pageIndex].blocks.last?.id
        self.project = project
    }

    private func binding<T>(for keyPath: WritableKeyPath<Block, T>, in block: Block) -> Binding<T> {
        Binding(
            get: {
                guard let pageIndex = selectedPageIndex,
                      let blockIndex = selectedBlockIndex,
                      let project else { return block[keyPath: keyPath] }
                return project.pages[pageIndex].blocks[blockIndex][keyPath: keyPath]
            },
            set: { newValue in
                guard var project,
                      let pageIndex = selectedPageIndex,
                      let blockIndex = selectedBlockIndex else { return }
                project.pages[pageIndex].blocks[blockIndex][keyPath: keyPath] = newValue
                self.project = project
            }
        )
    }

    private func renderedHTML(for page: SitePage?) -> String? {
        guard let page else { return nil }
        let body = ProjectIO.shared.renderBody(blocks: page.blocks)
        return """
        <!DOCTYPE html>
        <html lang="ja">
        \(page.headHTML)
        <body class="site">
        \(body)
        </body>
        </html>
        """
    }

    private func saveSelectedPage() {
        guard var project, let idx = selectedPageIndex else { return }
        let page = project.pages[idx]
        do {
            try ProjectIO.shared.save(page: page, in: project)
            status = "Saved \(page.filename)"
            reloadToken = UUID()
        } catch {
            status = "Save failed: \(error.localizedDescription)"
        }
        self.project = project
    }

    private func handleSync() {
        guard let project else { return }
        do {
            try ProjectIO.shared.syncBack(project: project)
            status = "Synced to original folder"
        } catch {
            status = "Sync failed: \(error.localizedDescription)"
        }
    }

    private func handleImport() async {
        guard let folder = ProjectIO.shared.chooseProjectFolder() else { return }
        do {
            let imported = try ProjectIO.shared.importProject(from: folder)
            await MainActor.run {
                project = imported
                selectedPageID = imported.pages.first?.id
                status = "Imported \(imported.name)"
            }
        } catch {
            await MainActor.run {
                status = "Import failed: \(error.localizedDescription)"
            }
        }
    }
}

// MARK: - Preview WebView

struct HTMLPreview: NSViewRepresentable {
    let html: String?
    let fileURL: URL?
    let viewport: Viewport
    let reloadToken: UUID
    let baseURL: URL?
    @Binding var status: String

    func makeNSView(context: Context) -> WKWebView {
        let webView = WKWebView()
        webView.setValue(false, forKey: "drawsBackground")
        webView.configuration.preferences.setValue(true, forKey: "developerExtrasEnabled")
        webView.navigationDelegate = context.coordinator
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        _ = reloadToken
        nsView.setFrameSize(viewport.size)
        if let html {
            nsView.loadHTMLString(html, baseURL: baseURL)
        } else if let fileURL {
            nsView.loadFileURL(fileURL, allowingReadAccessTo: baseURL ?? fileURL.deletingLastPathComponent())
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(status: $status)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        @Binding var status: String
        init(status: Binding<String>) { _status = status }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            status = "Preview loaded"
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            status = "Preview failed: \(error.localizedDescription)"
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            status = "Preview failed: \(error.localizedDescription)"
        }
    }
}

#Preview {
    ContentView()
        .frame(width: 1200, height: 700)
}

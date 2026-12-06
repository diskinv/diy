//
//  FileListView.swift
//  DiskInventoryY
//
//  Outline view showing file hierarchy
//

import SwiftUI
import AppKit

struct FileListView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Group {
            if let root = appState.displayRoot {
                FileOutlineView(root: root, selected: appState.selectedNode, appState: appState)
            }
        }
        .navigationTitle("Files")
    }
}

/// AppKit outline view. It loads only the rows on screen, so folders with huge numbers
/// of children stay fast. (A SwiftUI List of nested DisclosureGroups hung the app when
/// revealing a selection inside a big folder.)
struct FileOutlineView: NSViewRepresentable {
    let root: FileNode
    /// Passed in (not read from appState) so SwiftUI sees the selection change and calls
    /// updateNSView: root and appState stay the same objects when only the selection moves.
    let selected: FileNode?
    let appState: AppState

    func makeCoordinator() -> Coordinator {
        Coordinator(root: root, appState: appState)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let outline = NSOutlineView()
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("file"))
        column.resizingMask = .autoresizingMask
        outline.addTableColumn(column)
        outline.outlineTableColumn = column
        outline.headerView = nil
        outline.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        outline.style = .inset
        outline.usesAlternatingRowBackgroundColors = true
        outline.rowHeight = 22
        outline.dataSource = context.coordinator
        outline.delegate = context.coordinator

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = context.coordinator
        outline.menu = menu

        context.coordinator.outline = outline

        let scrollView = NSScrollView()
        scrollView.documentView = outline
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.update(root: root, selected: selected)
    }

    @MainActor
    final class Coordinator: NSObject, NSOutlineViewDataSource, NSOutlineViewDelegate, NSMenuDelegate {
        private static let cellID = NSUserInterfaceItemIdentifier("FileRow")

        private var root: FileNode
        private let appState: AppState
        weak var outline: NSOutlineView?
        /// Set while we change the selection ourselves, so we don't echo it back to AppState
        private var isSyncingSelection = false

        init(root: FileNode, appState: AppState) {
            self.root = root
            self.appState = appState
        }

        // MARK: Updates from SwiftUI

        func update(root newRoot: FileNode, selected: FileNode?) {
            guard let outline else { return }
            if newRoot !== root {
                root = newRoot
                outline.reloadData()
                outline.scrollRowToVisible(0)
            }
            reveal(selected, in: outline)
        }

        /// Expand the selected node's folders, then select and scroll to it
        private func reveal(_ node: FileNode?, in outline: NSOutlineView) {
            guard node !== selectedItem(in: outline) else { return }
            isSyncingSelection = true
            defer { isSyncingSelection = false }

            guard let node, let folders = foldersBetweenRoot(and: node) else {
                outline.deselectAll(nil)
                return
            }
            folders.forEach { outline.expandItem($0) }
            let row = outline.row(forItem: node)
            guard row >= 0 else { return }
            outline.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
            outline.scrollRowToVisible(row)
        }

        /// Folders from just below the root down to the node's parent, or nil if the node isn't under the root
        private func foldersBetweenRoot(and node: FileNode) -> [FileNode]? {
            var folders: [FileNode] = []
            var current = node.parent
            while let folder = current {
                if folder === root { return folders.reversed() }
                folders.append(folder)
                current = folder.parent
            }
            return nil
        }

        private func selectedItem(in outline: NSOutlineView) -> FileNode? {
            outline.selectedRow >= 0 ? outline.item(atRow: outline.selectedRow) as? FileNode : nil
        }

        private func node(_ item: Any?) -> FileNode {
            (item as? FileNode) ?? root
        }

        // MARK: Data source

        func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
            node(item).children.count
        }

        func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
            node(item).children[index]
        }

        func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
            let folder = node(item)
            return folder.isDirectory && !folder.children.isEmpty
        }

        // MARK: Delegate

        func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
            let file = node(item)
            let row = FileRow(node: file, maxSize: root.size, color: appState.color(for: file.kindName))
            if let view = outlineView.makeView(withIdentifier: Self.cellID, owner: nil) as? NSHostingView<FileRow> {
                view.rootView = row
                return view
            }
            let view = NSHostingView(rootView: row)
            view.sizingOptions = []
            view.identifier = Self.cellID
            return view
        }

        func outlineViewSelectionDidChange(_ notification: Notification) {
            guard !isSyncingSelection, let outline else { return }
            appState.selectedNode = selectedItem(in: outline)
        }

        // MARK: Context menu

        func menuNeedsUpdate(_ menu: NSMenu) {
            menu.removeAllItems()
            guard let outline, outline.clickedRow >= 0,
                  let file = outline.item(atRow: outline.clickedRow) as? FileNode else { return }

            func add(_ title: String, _ action: Selector, enabled: Bool = true) {
                let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
                item.target = self
                item.representedObject = file
                item.isEnabled = enabled
                menu.addItem(item)
            }

            add("Show in Finder", #selector(showInFinder(_:)))
            if file.isDirectory {
                add("Zoom Into", #selector(zoomInto(_:)))
            }
            menu.addItem(.separator())
            add("Move to Trash", #selector(moveToTrash(_:)), enabled: !file.isSpecialItem)
        }

        @objc private func showInFinder(_ sender: NSMenuItem) {
            guard let file = sender.representedObject as? FileNode else { return }
            NSWorkspace.shared.selectFile(file.path, inFileViewerRootedAtPath: "")
        }

        @objc private func zoomInto(_ sender: NSMenuItem) {
            guard let file = sender.representedObject as? FileNode else { return }
            appState.zoomInto(file)
        }

        @objc private func moveToTrash(_ sender: NSMenuItem) {
            guard let file = sender.representedObject as? FileNode else { return }
            do {
                try FileManager.default.trashItem(at: file.url, resultingItemURL: nil)
                appState.removeNode(file)
                outline?.reloadData()
            } catch {
                appState.errorMessage = error.localizedDescription
            }
        }
    }
}

struct FileRow: View {
    let node: FileNode
    let maxSize: UInt64
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: node.icon)
                .resizable()
                .frame(width: 16, height: 16)

            Text(node.name)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer()

            // Kind (for non-folders)
            if !node.isDirectory {
                Text(node.kindName)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }

            Text(FileSizeFormatter.string(from: node.size))
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 70, alignment: .trailing)

            SizeBar(size: node.size, maxSize: maxSize, color: color)
                .frame(width: 60)
        }
        .padding(.vertical, 2)
    }
}

struct SizeBar: View {
    let size: UInt64
    let maxSize: UInt64
    let color: Color

    var body: some View {
        GeometryReader { geometry in
            let fraction = maxSize > 0 ? CGFloat(size) / CGFloat(maxSize) : 0

            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.gray.opacity(0.2))

                Rectangle()
                    .fill(color)
                    .frame(width: geometry.size.width * fraction)
            }
        }
        .frame(height: 8)
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }
}

#Preview {
    let appState = AppState()

    let root = FileNode(url: URL(fileURLWithPath: "/"), isDirectory: true, size: 1000)
    let folder = FileNode(url: URL(fileURLWithPath: "/folder"), isDirectory: true, size: 600)
    let file1 = FileNode(url: URL(fileURLWithPath: "/folder/a.txt"), size: 100)
    let file2 = FileNode(url: URL(fileURLWithPath: "/folder/b.pdf"), size: 500)
    folder.children = [file1, file2]
    let file3 = FileNode(url: URL(fileURLWithPath: "/c.app"), isPackage: true, size: 400)
    root.children = [folder, file3]

    return FileListView()
        .environmentObject(appState)
        .frame(width: 400, height: 300)
        .onAppear {
            appState.rootNode = root
        }
}

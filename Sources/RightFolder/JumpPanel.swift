import AppKit
import FolderCore
import SwiftUI

/// The search field as an AppKit view. A SwiftUI TextField can't be used here: the panel refuses
/// to be key until the field is focused, so the field must make the panel keyable on mouse-down,
/// before it takes the keyboard. It also handles Return, ↑/↓, Tab, Escape and ⌃A…⌃L locally — no
/// event tap.
struct SearchInputField: NSViewRepresentable {
    var text: Binding<String>
    var onSubmit: @MainActor () -> Void
    var move: @MainActor (Int) -> Void
    /// Tab: complete a typed path. True goes up a folder.
    var complete: @MainActor (Bool) -> Void
    /// ⌃A…⌃L: go to the folder the key stands for.
    var quick: @MainActor (Character) -> Void
    var escape: @MainActor () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> Field {
        let field = Field()
        field.placeholderString = "Name, or / for a path…"
        field.isBordered = false
        field.drawsBackground = false
        field.font = .systemFont(ofSize: NSFont.systemFontSize)
        field.delegate = context.coordinator
        field.keyPressed = { key in context.coordinator.key(key) }
        field.editingChanged = { value in context.coordinator.edit(value) }
        return field
    }

    func updateNSView(_ field: Field, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        // The model is what the panel lists, and it follows the field through textDidChange. Only
        // write back when the model changed on its own (a new dialog cleared the search, say):
        // writing stringValue while the field is being edited resets the field editor and selects
        // everything, so the next keystroke would replace what was typed.
        let value = text.wrappedValue
        guard value != coordinator.reported else { return }
        coordinator.reported = value
        if let editor = field.currentEditor() as? NSTextView {
            editor.string = value
            editor.setSelectedRange(NSRange(location: (value as NSString).length, length: 0))
        } else if field.stringValue != value {
            field.stringValue = value
        }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: SearchInputField
        /// The last text the field handed to the model, so a model change can be told from an echo.
        var reported = ""
        init(_ parent: SearchInputField) { self.parent = parent }
        func edit(_ value: String) {
            reported = value
            parent.text.wrappedValue = value
        }
        func key(_ key: Key) {
            switch key {
            case .enter: parent.onSubmit()
            case .up: parent.move(-1)
            case .down: parent.move(1)
            case .tab: parent.complete(false)
            case .backtab: parent.complete(true)
            case let .quick(letter): parent.quick(letter)
            case .escape: parent.escape()
            }
        }

        /// While editing, AppKit sends command keys to the field editor, not the field's keyDown.
        /// Handling them here is what makes Return / arrows / Tab / Escape work reliably for typing.
        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            let command: Key?
            switch commandSelector {
            case #selector(NSResponder.insertNewline(_:)): command = .enter
            case #selector(NSResponder.moveUp(_:)): command = .up
            case #selector(NSResponder.moveDown(_:)): command = .down
            case #selector(NSResponder.insertTab(_:)): command = .tab
            case #selector(NSResponder.insertBacktab(_:)): command = .backtab
            case #selector(NSResponder.cancelOperation(_:)): command = .escape
            default: command = nil
            }
            guard let command else { return false }
            if command == .escape {
                // Escape clears what's typed first, and only puts the panel away when there's
                // nothing left to clear.
                guard parent.text.wrappedValue.isEmpty else {
                    textView.string = ""
                    edit("")
                    return true
                }
            }
            key(command)
            return true
        }
    }

    enum Key: Equatable {
        case enter, up, down, tab, backtab, escape
        case quick(Character)
    }

    final class Field: NSTextField {
        var keyPressed: ((Key) -> Void)?
        var editingChanged: ((String) -> Void)?

        // A click in this field is what should make the panel key; a click on a folder row must not.
        override var needsPanelToBecomeKey: Bool { true }

        override func keyDown(with event: NSEvent) {
            let key: Key?
            switch event.keyCode {
            case 36, 76: key = .enter
            case 126: key = .up
            case 125: key = .down
            case 48: key = event.modifierFlags.contains(.shift) ? .backtab : .tab
            case 53: key = .escape
            default: key = nil
            }
            guard let key else { return super.keyDown(with: event) }
            if key == .escape, !stringValue.isEmpty {
                stringValue = ""
                editingChanged?("")
                return
            }
            keyPressed?(key)
        }

        override func textDidChange(_ notification: Notification) {
            super.textDidChange(notification)
            // While editing, the field editor holds the text; the cell's value can lag a keystroke.
            editingChanged?((currentEditor() as? NSTextView)?.string ?? stringValue)
        }
    }
}

/// The field editor the panel's search box types into. ⌃A…⌃L pick a folder, so they're caught here
/// before the field editor's own line-editing bindings take them — ⌃A is "start of line", ⌃K
/// "delete to end of line", and so on.
final class QuickKeyTextView: NSTextView {
    var quickKey: ((Character) -> Bool)?

    override func keyDown(with event: NSEvent) {
        if let letter = QuickKeys.letter(for: event), quickKey?(letter) == true { return }
        super.keyDown(with: event)
    }
}

extension QuickKeys {
    /// The letter an event types with Control held and no other modifier, read from the keyboard
    /// layout, so ⌃A is wherever A is.
    static func letter(for event: NSEvent) -> Character? {
        let flags = event.modifierFlags
        guard flags.contains(.control), !flags.contains(.command), !flags.contains(.option) else { return nil }
        return letter(typed: event.charactersIgnoringModifiers)
    }
}

/// The panel beside a dialog: the folders it can go to, a click each.
struct JumpView: View {
    @ObservedObject var model: FolderModel
    var jump: @MainActor (String) -> Void = { _ in }
    var pin: @MainActor (String) -> Void = { _ in }
    var unpin: @MainActor (String) -> Void = { _ in }
    var turnOffHere: @MainActor () -> Void = {}
    var openWindow: @MainActor () -> Void = {}
    /// Escape: put the panel away and give the dialog its keyboard back.
    var dismiss: @MainActor () -> Void = {}
    /// ⌃A…⌃L: go to the folder the key stands for.
    var quick: @MainActor (Character) -> Void = { _ in }
    /// Told when the panel's own content changes height, so it can be resized in place.
    var onContentHeightChanged: @MainActor () -> Void = {}
    /// Your accent color in the app; a fixed blue in the screenshots.
    var tint = Color.accentColor

    static let width: CGFloat = 268
    /// How many folders the panel shows at once. Nine, so every quick key has a row on screen; a
    /// longer list scrolls rather than making the panel taller.
    static let visibleRows = 9
    /// A row and the space under it.
    static let rowHeight: CGFloat = 40
    /// A section title and the space around it.
    static let sectionHeight: CGFloat = 23
    /// The list's own scrolling coordinates, for working out which rows are on screen.
    private static let listSpace = "right-folder-list"

    /// Where each row is drawn in the list, as it scrolls.
    @State private var rowFrames: [String: CGRect] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            searchBar
            if model.searchActive {
                results
            } else if model.list.isEmpty {
                empty
            } else {
                list
            }
            if let message = model.message {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .symbolRenderingMode(.multicolor)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            footer
        }
        .frame(width: Self.width)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.separator, lineWidth: 0.5))
        .applyContentHeightChange(onQuery: model.searchText, rows: model.searchActive ? model.rowCount : model.list.all.count, note: model.message, action: onContentHeightChanged)
    }

    /// How tall the list may grow: nine rows plus the titles above them, then it scrolls.
    private func viewport(rows: Int, sections: Int) -> CGFloat {
        let shown = CGFloat(min(rows, Self.visibleRows))
        return shown * Self.rowHeight + CGFloat(sections) * Self.sectionHeight + 8
    }

    /// How many of the three section titles the panel is showing.
    private var filledSections: Int {
        [model.list.finder, model.list.favorites, model.list.recents].filter { !$0.isEmpty }.count
    }

    /// The folders, scrolling when there are more than fit. The quick keys and the highlight follow
    /// what's on screen: scrolling to other rows moves the keys with them, and picking one never
    /// scrolls the list.
    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    section(.finder, model.list.finder)
                    section(.favorite, model.list.favorites)
                    section(.recent, model.list.recents)
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 6)
            }
            .coordinateSpace(name: Self.listSpace)
            .frame(maxHeight: viewport(rows: model.list.all.count, sections: filledSections))
            .onPreferenceChange(ListRowFramesKey.self) { frames in
                rowFrames = frames
                reportOnScreenRows()
            }
            .applyListRevealChange(on: model.listReveal) { _ in
                // ↑/↓ moved the highlight: bring the row into view. Quick keys never come here,
                // which is what keeps them from scrolling the list.
                if let path = model.listSelection { proxy.scrollTo(path, anchor: .center) }
            }
        }
    }

    /// Tells the model which rows are on screen, so the quick keys stand for them. The window is
    /// the height the list is capped at: a shorter list shows every row, and a longer one scrolls
    /// inside it.
    private func reportOnScreenRows() {
        guard !rowFrames.isEmpty else { return }
        let height = viewport(rows: model.list.all.count, sections: filledSections)
        let viewport = CGRect(x: 0, y: 0, width: Self.width, height: height)
        let paths = QuickKeys.onScreen(model.list.all.map(\.path), frames: rowFrames, viewport: viewport)
        assumeMainActor { model.setVisibleListPaths(paths) }
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrowshape.turn.up.right")
                .foregroundStyle(.secondary)
            Text(model.dialog?.kind == .save ? "Save to…" : "Open from…")
                .font(.headline)
            Spacer()
            Menu {
                Button("Open Right Folder…", action: openWindow)
                if let app = model.dialog?.appName {
                    Button("Turn Off in \(Describe.safe(app, limit: 30))", action: turnOffHere)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("More")
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }

    private var searchBar: some View {
        HStack(spacing: 6) {
            Image(systemName: model.searchMode == .path ? "folder" : "magnifyingglass")
                .font(.caption)
                .foregroundStyle(.secondary)
            searchField
            if model.searchActive {
                Button {
                    model.setSearch("")
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear search")
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.primary.opacity(0.04))
    }

    private var searchField: some View {
        SearchInputField(
            text: Binding(get: { model.searchText }, set: { model.setSearch($0) }),
            onSubmit: { Task { await model.chooseSearchResult() } },
            move: { model.moveSelection(by: $0) },
            complete: { model.tabComplete(backwards: $0) },
            quick: { quick($0) },
            escape: { dismiss() }
        )
        .frame(height: 22)
        .accessibilityLabel("Find a folder, or type a path")
    }

    /// What the search box found: folders you've used, or folders inside the path being typed.
    private var results: some View {
        let entries = model.searchMode == .path ? model.pathResults : model.searchResults.map(\.entry)
        let keys = model.quickKeys
        return Group {
            if entries.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.searchMode == .path ? "Nothing there" : "No matching folders")
                        .font(.callout.weight(.medium))
                    Text(model.searchMode == .path
                         ? "No folder starts with that. Keep typing, or press ⇧Tab for the folder above."
                         : "Try fewer letters. Searches favorites and recent folders.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.searchMode == .path ? "Folders" : "Matches")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.top, 6)
                        ForEach(Array(entries.enumerated()), id: \.element.path) { index, entry in
                            folderRow(entry, key: keys[entry.path], selected: index == model.searchSelection)
                        }
                    }
                    .padding(.horizontal, 6)
                    .padding(.bottom, 6)
                }
                .frame(maxHeight: viewport(rows: entries.count, sections: 1))
            }
        }
    }

    /// A folder's row: a click or its quick key goes there, the pin keeps it.
    private func folderRow(_ entry: FolderEntry, key: Character?, selected: Bool = false) -> some View {
        let enabled = entry.availability.canJump && model.jumping == nil
        return HStack(spacing: 6) {
            Button {
                if model.searchActive {
                    Task { await model.chooseSearchResult(path: entry.path) }
                } else {
                    jump(entry.path)
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: Self.symbol(entry.info.place))
                        .font(.system(size: 15))
                        .foregroundStyle(entry.availability.canJump ? tint : Color.secondary)
                        .frame(width: 20)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(Describe.safe(entry.info.name, limit: 40))
                            .font(.callout)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        // A network folder's icon already says so; its server's name says more.
                        Text(entry.availability == .network ? Describe.safe(entry.info.location, limit: 60) : Describe.availability(entry.availability) ?? Describe.safe(entry.info.location, limit: 60))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.head)
                    }
                    Spacer(minLength: 0)
                    if model.jumping == entry.path {
                        ProgressView().controlSize(.small)
                    } else if entry.isOpenInFinder {
                        Image(systemName: "macwindow")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .help("Open in Finder")
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!enabled)
            .help(Describe.safe(Paths.abbreviate(entry.path, home: NSHomeDirectory()), limit: 300))

            // The key that goes here without the mouse. Folders that can't be gone to have none.
            if let key {
                Text(QuickKeys.label(key))
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 22, alignment: .trailing)
                    .accessibilityLabel("Press \(QuickKeys.label(key))")
            }

            Button {
                entry.source == .favorite ? unpin(entry.path) : pin(entry.path)
            } label: {
                Image(systemName: entry.source == .favorite ? "pin.fill" : "pin")
                    .font(.caption)
                    .foregroundStyle(entry.source == .favorite ? tint : Color.secondary)
            }
            .buttonStyle(.plain)
            .help(entry.source == .favorite ? "Remove from Favorites" : "Add to Favorites")
            .accessibilityLabel(entry.source == .favorite ? "Unpin \(Describe.safe(entry.info.name))" : "Pin \(Describe.safe(entry.info.name))")
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        // A fixed height, so the nine rows the panel shows are exactly nine rows: the viewport is
        // worked out from this.
        .frame(height: Self.rowHeight - 2)
        .background(selected && enabled ? tint.opacity(0.16) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .opacity(entry.availability.canJump ? 1 : 0.55)
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("No folders yet")
                .font(.callout.weight(.medium))
            Text("Open a folder in Finder, or pin one from Right Folder's menu, and it shows up here.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private func section(_ source: FolderEntry.Source, _ entries: [FolderEntry]) -> some View {
        if !entries.isEmpty {
            Text(Describe.section(source))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.top, 6)
                .padding(.bottom, 1)
            ForEach(entries) { entry in
                folderRow(entry, key: model.quickKeys[entry.path], selected: entry.path == model.selectedListPath)
                    .id(entry.path)
                    .background(GeometryReader { geometry in
                        let frame = geometry.frame(in: .named(Self.listSpace))
                        Color.clear.preference(key: ListRowFramesKey.self, value: [entry.path: frame])
                    })
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 4) {
            if model.searchMode == .path {
                Text("Tab").font(.caption.monospaced().weight(.medium))
                Text("completes").font(.caption)
                Text("·").font(.caption)
                Text("⇧Tab goes up").font(.caption)
            } else {
                Text(Describe.shortcut).font(.caption.monospaced().weight(.medium))
                Text("next").font(.caption)
                Text("·").font(.caption)
                Text("add ⇧ to go back").font(.caption)
            }
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
    }

    static func symbol(_ place: FolderInfo.Place) -> String {
        switch place {
        case .home: "house"
        case .desktop: "menubar.dock.rectangle"
        case .documents: "doc"
        case .downloads: "arrow.down.circle"
        case .iCloud: "icloud"
        case .volume: "externaldrive"
        case .network: "network"
        case .folder: "folder"
        }
    }
}

/// The panel beside a dialog. It is always keyable, but `becomesKeyOnlyIfNeeded` means a click on
/// a folder row leaves the dialog in charge — the panel only takes the keyboard when it appears or
/// when you click its text field. Keeping this fixed (rather than flipping canBecomeKey) is what
/// makes searching work every time, not just the first.
final class JumpWindow: NSPanel {
    /// Escape with the keyboard on the panel but not in the text field — after a click on a row,
    /// say — still closes it. While the field is editing, its delegate handles Escape first.
    var escape: (() -> Void)?
    /// ⌃A…⌃L with the keyboard on the panel but not in its text field.
    var quickKey: ((Character) -> Bool)?
    /// The one editor the panel's field types into.
    private var editor: QuickKeyTextView?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// The panel's search box types into an editor that knows the quick keys. A custom field
    /// editor rather than a key monitor: nothing outside the panel's own text is ever looked at.
    override func fieldEditor(_ create: Bool, for object: Any?) -> NSText? {
        if let editor { return editor }
        guard create else { return nil }
        let editor = QuickKeyTextView()
        editor.isFieldEditor = true
        editor.isRichText = false
        editor.quickKey = { [weak self] letter in self?.quickKey?(letter) ?? false }
        self.editor = editor
        return editor
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53, let escape {
            escape()
            return
        }
        if let letter = QuickKeys.letter(for: event), quickKey?(letter) == true { return }
        super.keyDown(with: event)
    }
}

/// Where each list row is drawn, in the list's own scrolling coordinates.
private struct ListRowFramesKey: PreferenceKey {
    static var defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

/// Fires when ↑/↓ moved the list's highlight, bridging the macOS 13 and 14 `onChange` signatures.
struct ListRevealChange: ViewModifier {
    let reveal: Int
    let action: @MainActor (Int) -> Void
    func body(content: Content) -> some View {
        if #available(macOS 14, *) {
            content.onChange(of: reveal) { _, new in action(new) }
        } else {
            content.onChange(of: reveal) { new in action(new) }
        }
    }
}

extension View {
    func applyListRevealChange(on reveal: Int, action: @escaping @MainActor (Int) -> Void) -> some View {
        modifier(ListRevealChange(reveal: reveal, action: action))
    }
}

/// Fires the resize callback when what the panel shows changes height. Split out to bridge the
/// macOS 13 and 14 `onChange` signatures without repeating the body.
struct ContentHeightChange: ViewModifier {
    let query: String
    let rows: Int
    /// A message appearing or going away changes the height too.
    let note: String?
    let action: @MainActor () -> Void
    func body(content: Content) -> some View {
        if #available(macOS 14, *) {
            content
                .onChange(of: query) { _, _ in action() }
                .onChange(of: rows) { _, _ in action() }
                .onChange(of: note) { _, _ in action() }
        } else {
            content
                .onChange(of: query) { _ in action() }
                .onChange(of: rows) { _ in action() }
                .onChange(of: note) { _ in action() }
        }
    }
}

extension View {
    func applyContentHeightChange(onQuery: String, rows: Int, note: String?, action: @escaping @MainActor () -> Void) -> some View {
        modifier(ContentHeightChange(query: onQuery, rows: rows, note: note, action: action))
    }
}

/// Takes clicks without needing to be focused first.
final class ClickThroughHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class JumpPanelController {
    private let panel: JumpWindow
    private let host: ClickThroughHostingView<JumpView>
    /// The last dialog frame, in Accessibility coordinates, used to keep resize from drifting.
    private var anchor: CGRect?

    /// Tall enough for nine folders, the three section titles above them, and the panel's own
    /// header, search box and footer. Anything longer scrolls inside that.
    static let maxHeight: CGFloat = 620
    /// Even with one folder, give the panel room to be useful while searching.
    static let minHeight: CGFloat = 240

    init(view: JumpView) {
        host = ClickThroughHostingView(rootView: view)
        panel = JumpWindow(contentRect: NSRect(x: 0, y: 0, width: JumpView.width, height: 200), styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        panel.becomesKeyOnlyIfNeeded = true
        panel.isFloatingPanel = true
        // Above dialogs, which sit at the modal panel level, and below menus.
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.modalPanel.rawValue + 1)
        panel.collectionBehavior = [.fullScreenAuxiliary, .transient, .ignoresCycle, .moveToActiveSpace]
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.contentView = host
        panel.escape = { assumeMainActor { view.dismiss() } }
        panel.quickKey = { letter in
            assumeMainActor {
                view.quick(letter)
                return true
            }
        }
    }

    var isVisible: Bool { panel.isVisible }

    /// Whether the search field holds the cursor, so typing goes to the panel rather than the
    /// dialog. True from the moment the panel appears.
    var isEditingSearch: Bool {
        guard let field = searchField(in: host), let editor = panel.firstResponder as? NSTextView else { return false }
        return editor.delegate === field
    }

    /// Gives the keyboard back to the dialog before a jump sends any keys. Ordering the panel out
    /// is what reliably makes it stop being key: makeFirstResponder(nil) alone can leave the key
    /// window on the panel, and hiding the whole app caused search focus to fail after the first
    /// use. Jumper still re-checks the dialog is in front and the Go to Folder field has the
    /// keyboard before Return, so a failure here cannot click Save in the wrong place.
    func releaseKeyboard() {
        guard panel.isKeyWindow else { return }
        panel.makeFirstResponder(nil)
        panel.orderOut(nil)
    }

    /// Shows the panel beside a dialog whose frame is in Accessibility's coordinates.
    func show(beside dialog: CGRect?) {
        guard let main = NSScreen.screens.first else { return }
        let mainHeight = main.frame.height
        let screens = NSScreen.screens.map { Placement.flip($0.visibleFrame, mainHeight: mainHeight) }
        let resolved = dialog ?? Placement.flip(main.visibleFrame, mainHeight: mainHeight).insetBy(dx: 200, dy: 120)
        anchor = resolved
        let frame = Placement.flip(Placement.frame(beside: resolved, size: measuredSize(), screens: screens), mainHeight: mainHeight)
        panel.setFrame(frame, display: true)
        if !panel.isVisible {
            panel.orderFrontRegardless()
            // The panel arrives with the keyboard already in the search box, so you can type the
            // moment a dialog opens. Escape or a jump hands it back to the dialog.
            takeKeyboard()
        }
    }

    /// Makes the panel key and puts the cursor in the search field. A nonactivating panel takes the
    /// keyboard without activating the app, so the dialog stays the frontmost app and the checks
    /// Jumper makes before typing still hold.
    private func takeKeyboard() {
        panel.makeKey()
        guard let field = searchField(in: host) else { return }
        panel.makeFirstResponder(field)
    }

    /// The AppKit field inside the SwiftUI content, found by walking the view tree.
    private func searchField(in view: NSView) -> SearchInputField.Field? {
        if let field = view as? SearchInputField.Field { return field }
        for subview in view.subviews {
            if let found = searchField(in: subview) { return found }
        }
        return nil
    }

    /// Re-measures and applies a new height in place against the same dialog anchor. Using the
    /// panel's own frame as an anchor would re-apply Placement's gap and drift it on every resize.
    func resize() {
        guard panel.isVisible, let anchor, let main = NSScreen.screens.first else { return }
        let mainHeight = main.frame.height
        let screens = NSScreen.screens.map { Placement.flip($0.visibleFrame, mainHeight: mainHeight) }
        let frame = Placement.flip(Placement.frame(beside: anchor, size: measuredSize(), screens: screens), mainHeight: mainHeight)
        panel.setFrame(frame, display: true)
    }

    private func measuredSize() -> CGSize {
        host.layoutSubtreeIfNeeded()
        let available = NSScreen.screens.first?.visibleFrame.height ?? Self.maxHeight
        let height = min(max(host.fittingSize.height, Self.minHeight), min(Self.maxHeight, available - 40))
        return CGSize(width: JumpView.width, height: height)
    }

    func hide() {
        if panel.isKeyWindow { releaseKeyboard() }
        panel.orderOut(nil)
    }
}

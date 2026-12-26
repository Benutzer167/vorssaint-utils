// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Island Capture contributors
#if ISLAND_LAB || ISLAND_FORK
import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// A document holds one original and the current composite. Undo retains
/// only vector marks. Exports never read the original after a mark is added.
final class IslandShot: Identifiable {
    let id = UUID()
    let original: CGImage
    let scale: CGFloat
    let source: String?
    var saved = false
    private(set) var marks: [ScreenshotSupport.Annotation] = []
    private(set) var image: CGImage
    private var prepared: Data?
    private var revision = 0
    static let encoder = DispatchQueue(label: "island.png", qos: .userInitiated)
    init(_ image: CGImage, scale: CGFloat, source: String?) {
        self.original = image
        self.image = image
        self.scale = scale
        self.source = source
        prepare()
    }
    var name: String { "Screenshot-\(id.uuidString.prefix(8)).png" }
    var size: CGSize { CGSize(width: image.width, height: image.height) }

    private func prepare() {
        revision += 1
        let expected = revision
        prepared = nil
        Self.encoder.async { [weak self] in
            guard let (image, scale) = DispatchQueue.main.sync(execute: { () -> (CGImage, CGFloat)? in
                guard let self, self.revision == expected else { return nil }
                return (self.image, self.scale)
            }) else { return }
            let bytes = ScreenshotRenderer.pngData(from: image, scale: scale)
            DispatchQueue.main.async { [weak self] in
                if self?.revision == expected { self?.prepared = bytes }
            }
        }
    }

    func png() throws -> Data {
        guard let data = prepared ?? ScreenshotRenderer.pngData(from: image, scale: scale)
        else { throw CocoaError(.fileWriteUnknown) }
        return data
    }

    @discardableResult
    func apply(_ next: [ScreenshotSupport.Annotation]) -> Bool {
        var samples = ScreenshotRenderer.BlurSources.none
        if next.contains(where: { $0.tool == .pixelate }) {
            guard let sample = ScreenshotRenderer.softBlurredImage(from: original, level: 4) else { return false }
            samples.softBlurs[4] = sample
        }
        // Opaque masks always win, even when a later blur overlaps one.
        let ordered = next.filter { $0.tool != .redact } + next.filter { $0.tool == .redact }
        if next.isEmpty { image = original }
        else {
            guard let rendered = ScreenshotRenderer.renderExport(
                baseImage: original, annotations: ordered, blurSources: samples, scale: scale,
                annotationShadowsEnabled: false, watermark: .init(), watermarkImage: nil,
                style: .init(), fill: .none, downscaleTo1x: false) else { return false }
            image = rendered.image
        }
        marks = next
        saved = false
        prepare()
        return true
    }

    func dragURL() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("Island-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false,
                                                attributes: [.posixPermissions: 0o700])
        let url = root.appendingPathComponent(name)
        do { try png().write(to: url, options: .withoutOverwriting) }
        catch { try? FileManager.default.removeItem(at: root); throw error }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now()+3600) {
            try? FileManager.default.removeItem(at: url)
            try? FileManager.default.removeItem(at: root)
        }
        return url
    }
}

final class IslandStack: ObservableObject {
    static let shared = IslandStack()
    enum Tool { case hand, pen, blur, mask }
    @Published var items: [IslandShot] = []
    @Published var selected: Set<UUID> = []
    @Published var focus: UUID?
    @Published var tool: Tool = .hand
    @Published var large = false
    @Published var multiple = false
    @Published var message = ""
    var source: String?
    private var anchor: UUID?
    private var timer: DispatchWorkItem?
    private var dismiss: DispatchWorkItem?
    // Use the same height for all counts with a filmstrip. Only resize at its boundaries.
    var previewHeight: CGFloat {
        guard !items.isEmpty else { return 40 }
        return (large ? 382 : 232) + (items.count > 1 ? 52 : 0)
    }
    var active: IslandShot? { items.first { $0.id == focus } }
    var selection: [IslandShot] { items.filter { selected.contains($0.id) } }
    func feedback(_ text: String) {
        timer?.cancel()
        message = text
        let clear = DispatchWorkItem { [weak self] in self?.message = "" }
        timer = clear
        DispatchQueue.main.asyncAfter(deadline: .now()+2, execute: clear)
    }
    func identifyWindow(_ id: CGWindowID) {
        let info = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]]
        source = info?.first?[kCGWindowOwnerName as String] as? String
    }
    func capture() {
        dismiss?.cancel()
        source = nil
        if items.count >= 12 {
            NotchService.shared.open(.captures)
            feedback("Stapel voll · erst Bilder entfernen")
            return
        }
        NotchService.shared.collapse()
        DispatchQueue.main.asyncAfter(deadline: .now()+0.18) {
            ScreenshotService.shared.capture()
        }
    }
    func receive(_ capture: ScreenshotSelectionController.Capture) {
        append(capture.image, scale: capture.scale, source: source)
        source = nil
        NotchService.shared.open(.captures, takeFocus: false)
        dismiss?.cancel()
        let hide = DispatchWorkItem { NotchService.shared.finishLabPreview() }
        dismiss = hide
        DispatchQueue.main.asyncAfter(deadline: .now()+2.4, execute: hide)
    }
    func append(_ image: CGImage, scale: CGFloat, source: String?) {
        guard items.count < 12 else { feedback("Stapel voll · 12 Bilder"); return }
        let item = IslandShot(image, scale: scale, source: source)
        let previous = previewHeight
        items.insert(item, at: 0)
        single(item)
        resetPreview(previousHeight: previous)
    }
    func single(_ item: IslandShot) {
        selected = [item.id]; focus = item.id; anchor = item.id; multiple = false; tool = .hand
    }
    func choose(_ item: IslandShot, flags: NSEvent.ModifierFlags) {
        if flags.contains(.shift), let first = items.firstIndex(where: { $0.id == anchor }),
           let last = items.firstIndex(where: { $0.id == item.id }) {
            selected = Set(items[min(first,last)...max(first,last)].map(\.id))
            focus = item.id; tool = .hand
        } else if flags.contains(.command) || multiple {
            if selected.contains(item.id) {
                guard selected.count > 1 else { return }
                selected.remove(item.id)
                if focus == item.id { focus = selection.first?.id }
            } else { selected.insert(item.id); focus = item.id }
            anchor = focus; tool = .hand
        } else { single(item) }
    }
    func all() {
        selected = Set(items.map(\.id)); tool = .hand; multiple = true
    }
    private func resetPreview(previousHeight: CGFloat) {
        dismiss?.cancel()
        large = false
        tool = .hand
        let island = NotchService.shared
        if previousHeight != previewHeight, island.expanded, island.selected == .captures {
            island.refreshPresentation()
        }
    }
    func zoom(_ flag: Bool) {
        dismiss?.cancel()
        guard active != nil, large != flag else { return }
        large = flag
        NotchService.shared.refreshPresentation()
    }
    func use(_ next: Tool) {
        guard selected.count == 1 else { return }
        dismiss?.cancel()
        tool = tool == next ? .hand : next
    }
    func undo() {
        guard selected.count == 1, let item = active, !item.marks.isEmpty else { return }
        if !item.apply(Array(item.marks.dropLast())) { feedback("Rückgängig fehlgeschlagen") }
        objectWillChange.send()
    }
    func remove() {
        let previous = previewHeight
        let targets = selected
        items.removeAll { targets.contains($0.id) }
        if let first = items.first { single(first) }
        else { focus = nil; anchor = nil; selected = []; multiple = false }
        resetPreview(previousHeight: previous)
    }
    func key(_ event: NSEvent) -> Bool {
        dismiss?.cancel()
        let flags = event.modifierFlags.intersection([.command,.shift,.option,.control])
        let key = event.charactersIgnoringModifiers?.lowercased()
        if event.keyCode == 53 {
            if tool != .hand { tool = .hand }
            else if large { zoom(false) }
            else if let active, multiple || selected.count > 1 { single(active) }
            else { return false }
            return true
        }
        guard active != nil else { return false }
        if flags == .command {
            switch key {
            case "a": all()
            case "s": save()
            case "z": undo()
            case "c": copy()
            default: return false
            }
        } else if flags.isEmpty {
            switch key {
            case " ": zoom(!large)
            case "p": use(.pen)
            case "b": use(.blur)
            case "r": use(.mask)
            case "v": use(.hand)
            default: return false
            }
        } else { return false }
        return true
    }
    func copy() {
        guard selection.count == 1, let item = active, let data = try? item.png() else { return }
        NSPasteboard.general.clearContents()
        feedback(NSPasteboard.general.setData(data, forType: .png) ? "Kopiert" : "Kopieren fehlgeschlagen")
    }
    func save(choose: Bool = false) {
        let shots = selection
        guard !shots.isEmpty else { return }
        var folder: URL?
        if choose {
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true; panel.canChooseFiles = false
            panel.canCreateDirectories = true; panel.prompt = "Hier sichern"
            guard panel.runModal() == .OK, let url = panel.url else { return }
            folder = url
        }
        var done = 0
        do {
            for shot in shots {
                let destination: URL
                if let folder { destination = folder }
                else {
                    let desktop = try FileManager.default.url(for: .desktopDirectory, in: .userDomainMask,
                                                               appropriateFor: nil, create: true)
                    let configured = UserDefaults.standard.string(forKey: DefaultsKey.screenshotSaveFolder) ?? ""
                    let base = configured.isEmpty ? desktop.appendingPathComponent("Screenshots", isDirectory: true)
                        : URL(fileURLWithPath: (configured as NSString).expandingTildeInPath, isDirectory: true)
                    let name = (shot.source ?? "").components(separatedBy: CharacterSet(charactersIn: "/:").union(.controlCharacters)).joined(separator: "-").trimmingCharacters(in: .whitespacesAndNewlines)
                    destination = name.isEmpty || name.hasPrefix(".") ? base : base.appendingPathComponent(String(name.prefix(64)), isDirectory: true)
                    try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
                    guard destination.resolvingSymlinksInPath().path == destination.standardizedFileURL.path else { throw CocoaError(.fileWriteNoPermission) }
                }
                let name = ScreenshotSupport.uniqueFileName(shot.name) { candidate in
                    FileManager.default.fileExists(atPath: destination.appendingPathComponent(candidate).path)
                }
                let url = destination.appendingPathComponent(name)
                try shot.png().write(to: url, options: .withoutOverwriting)
                ScreenshotSupport.markAsScreenCapture(url)
                shot.saved = true
                done += 1
            }
            feedback("\(done) gesichert")
        } catch { feedback("\(done) von \(shots.count) gesichert · Ordner prüfen") }
        objectWillChange.send()
    }
    func importFiles() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png,.jpeg,.heic,.tiff]
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            if let img = NSImage(contentsOf: url), let capture = ScreenshotService.imageCapture(from: img) {
                append(capture.image, scale: capture.scale, source: nil)
            }
        }
        NotchService.shared.open(.captures)
    }
    func samples() {
        for (index,title) in ["Projektplan","Design-Review","Wochenübersicht"].enumerated() {
            append(Self.sample(index, title), scale: 2, source: nil)
        }
        NotchService.shared.open(.captures)
    }
    static func sample(_ index: Int, _ title: String) -> CGImage {
        let picture = NSImage(size: NSSize(width: 1080, height: 550))
        picture.lockFocus()
        NSColor(white: 0.97, alpha: 1).setFill()
        CGRect(origin: .zero, size: picture.size).fill()
        (title as NSString).draw(at: .init(x: 62, y: 430), withAttributes: [.font: NSFont.systemFont(ofSize: 46,weight:.semibold), .foregroundColor: NSColor.black])
        ("Beispiel   /   test@example.org" as NSString).draw(at: .init(x: 64,y: 380), withAttributes: [.font:NSFont.systemFont(ofSize: 25),.foregroundColor:NSColor.darkGray])
        [NSColor.systemOrange,.systemTeal,.systemBlue][index].setFill()
        for x in 0..<8 {
            let r = CGRect(x: 64+121*x, y: 55, width: 85, height: 65+(x*107+index*75)%225)
            NSBezierPath(roundedRect: r, xRadius: 12, yRadius: 12).fill()
        }
        picture.unlockFocus()
        return picture.cgImage(forProposedRect: nil, context: nil, hints: nil)!
    }
}
#endif

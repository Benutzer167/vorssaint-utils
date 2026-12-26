// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Island Capture contributors
#if ISLAND_LAB || ISLAND_FORK
import SwiftUI
import AppKit

struct IslandCount: View {
    @ObservedObject private var stack = IslandStack.shared
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "photo.stack")
            Text(String(stack.items.count)).monospacedDigit()
        }
        .font(.system(size: 11,weight: .medium)).foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct IslandStackView: View {
    let size: CGSize
    @ObservedObject private var stack = IslandStack.shared
    @State private var confirmRemoval = false
    private var count: Int { stack.selected.count }
    var body: some View {
        VStack(spacing: 8) {
            if let shot = stack.active {
                preview(shot)
                film
                actions(shot)
                HStack(spacing: 5) {
                    if !stack.message.isEmpty { Text(stack.message) }
                    else if count > 1 { Text("\(count) ausgewählt · zusammen ziehen oder sichern") }
                    else if stack.tool == .blur { Text("Weichzeichnen · für sensible Daten Schwärzen wählen") }
                    else if stack.tool != .hand { Text("Im Bild zeichnen · zum Export unten am Griff ziehen") }
                    else { Text(shot.saved ? "Gesichert" : (shot.source.map { "Screenshots / " + $0 } ?? "Temporär · \(stack.items.count) / 12")) }
                    Spacer(minLength: 0)
                    if stack.multiple { Button("Alle") { stack.all() } }
                    Button(stack.multiple || count > 1 ? "Fertig" : "Auswählen") {
                        if stack.multiple || count > 1 { stack.single(shot) }
                        else { stack.multiple = true; stack.tool = .hand }
                    }.foregroundStyle(.white)
                }
                .font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                .lineLimit(1).buttonStyle(.plain).padding(.horizontal, 4)
            } else {
                Spacer()
                Image(systemName: "photo.stack").font(.system(size: 34, weight: .light)).foregroundStyle(.secondary)
                Text("Noch keine Aufnahmen").font(.system(size: 17, weight: .semibold))
                Text("Dein Stapel bleibt bis zum Beenden auf diesem Mac.").foregroundStyle(.secondary)
                HStack {
                    Button("Beispielbilder") { stack.samples() }
                    Button("Bilder öffnen …") { stack.importFiles() }
                    Button("Aufnehmen") { stack.capture() }.buttonStyle(.borderedProminent)
                }.padding(.top, 8)
                Spacer()
            }
        }
        .frame(width: size.width, height: size.height)
        .alert("Aus dem Stapel entfernen?", isPresented: $confirmRemoval) {
            Button("Abbrechen", role: .cancel) {}
            Button("Entfernen", role: .destructive) { stack.remove() }
        } message: { Text("Ungesicherte Änderungen gehen verloren. Gesicherte Dateien bleiben erhalten.") }
    }

    private func preview(_ shot: IslandShot) -> some View {
        GeometryReader { proxy in
            let ratio = min(proxy.size.width / shot.size.width, proxy.size.height / shot.size.height)
            let bounds = CGSize(width: shot.size.width * ratio, height: shot.size.height * ratio)
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.055))
                Image(decorative: shot.image, scale: 1)
                    .resizable().interpolation(.high)
                    .frame(width: bounds.width, height: bounds.height)
                    .overlay { IslandPointer(shot: shot, role: .canvas, stack: stack) }
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }.frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private var film: some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(stack.items) { shot in
                        let picked = stack.selected.contains(shot.id)
                        Image(decorative: shot.image, scale: 1)
                            .resizable().aspectRatio(contentMode: .fit)
                            .frame(width: 76, height: 45).background(.white.opacity(0.09))
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                            .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(picked ? Color.accentColor : .white.opacity(0.15), lineWidth: picked ? 2 : 1) }
                            .overlay(alignment: .topTrailing) {
                                if stack.multiple || count > 1 {
                                    Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                                        .symbolRenderingMode(.palette).foregroundStyle(.white, Color.accentColor)
                                        .background(.black.opacity(0.6), in: Circle()).padding(3)
                                }
                            }
                            .overlay { IslandPointer(shot: shot, role: .thumbnail, stack: stack) }
                            .id(shot.id)
                    }
                }
            }.frame(height: 46)
            .onChange(of: stack.focus, initial: true) { _, id in if let id { reader.scrollTo(id) } }
        }
    }

    private func icon(_ symbol: String, _ label: String, active: Bool = false,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 14, weight: .medium))
                .frame(width: 29, height: 29)
                .background(active ? Color.accentColor : Color.white.opacity(0.085), in: RoundedRectangle(cornerRadius: 8))
        }.buttonStyle(.plain).help(label).accessibilityLabel(label)
    }

    private func actions(_ shot: IslandShot) -> some View {
        HStack(spacing: 5) {
            icon("camera", "Aufnehmen") { stack.capture() }
            icon(stack.large ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right", "Größe wechseln · Leertaste") { stack.zoom(!stack.large) }
            if count == 1 {
                icon("pencil.tip", "Stift · P", active: stack.tool == .pen) { stack.use(.pen) }
                icon("drop.halffull", "Weichzeichnen · B", active: stack.tool == .blur) { stack.use(.blur) }
                icon("rectangle.fill", "Deckend schwärzen · R", active: stack.tool == .mask) { stack.use(.mask) }
                icon("arrow.uturn.backward", "Rückgängig · ⌘Z") { stack.undo() }.disabled(shot.marks.isEmpty)
                icon("doc.on.doc", "Kopieren · ⌘C") { stack.copy() }
            }
            Spacer(minLength: 1)
            HStack(spacing: 4) {
                Image(systemName: "hand.draw")
                Text(count > 1 ? "\(count) ziehen" : "Ziehen")
            }
            .font(.system(size: 12,weight: .medium)).padding(.horizontal, 7).frame(height: 29)
            .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 8))
            .overlay { IslandPointer(shot: shot, role: .handle, stack: stack) }
            .help("Bearbeitete Auswahl als PNG in andere Apps ziehen")
            icon("square.and.arrow.down", "Sichern · ⌘S") { stack.save() }
            Menu {
                if count == 1 {
                    Button("Im vollständigen Editor öffnen") {
                        NotchService.shared.collapse()
                        ScreenshotService.shared.openEditor(with: .init(image: shot.image, scale: shot.scale, anchorRect: .zero))
                    }
                }
                Button("In Ordner sichern …") { stack.save(choose: true) }
                Button("Bilder öffnen …") { stack.importFiles() }
                Button("Alle auswählen") { stack.all() }
                Divider()
                Button("Aus Stapel entfernen …", role: .destructive) { confirmRemoval = true }
            } label: { Image(systemName: "ellipsis.circle").frame(width: 24, height: 28) }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help("Weitere Aktionen")
        }
    }
}

/// One AppKit owner for a gesture, from mouseDown to mouseUp. No hit testing
/// against previous annotations. The film and grip are always drag sources.
private struct IslandPointer: NSViewRepresentable {
    enum Role { case canvas, thumbnail, handle }
    let shot: IslandShot
    let role: Role
    let stack: IslandStack
    func makeNSView(context: Context) -> Surface { Surface() }
    func updateNSView(_ view: Surface, context: Context) {
        view.shot = shot; view.role = role; view.stack = stack
        view.window?.invalidateCursorRects(for: view)
    }
    final class Surface: NSView, NSDraggingSource {
        var shot: IslandShot!
        var role = Role.thumbnail
        var stack: IslandStack!
        private var start: CGPoint?
        private var path: [CGPoint] = []
        private var tool = IslandStack.Tool.hand
        private var flags: NSEvent.ModifierFlags = []
        private var target: UUID?
        override var isFlipped: Bool { true }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func resetCursorRects() {
            if stack != nil { addCursorRect(bounds, cursor: role == .canvas && stack.tool != .hand ? .crosshair : .openHand) }
        }
        private func local(_ e: NSEvent) -> CGPoint {
            let p = convert(e.locationInWindow, from: nil)
            return CGPoint(x: min(bounds.width,max(0,p.x)), y: min(bounds.height,max(0,p.y)))
        }
        override func mouseDown(with event: NSEvent) {
            start = local(event); flags = event.modifierFlags; target = shot.id
            tool = role == .canvas ? stack.tool : .hand
            path = [local(event)]
        }
        override func mouseDragged(with event: NSEvent) {
            guard let start, target == shot.id else { return }
            let p = local(event)
            if tool != .hand {
                path.append(p); needsDisplay = true; return
            }
            let pos = convert(event.locationInWindow, from: nil)
            guard hypot(pos.x-start.x, pos.y-start.y) >= 3 else { return }
            self.start = nil
            let shots = stack.selected.contains(shot.id) ? stack.selection : [shot!]
            do {
                let items = try shots.enumerated().map { index, shot -> NSDraggingItem in
                    let item = NSDraggingItem(pasteboardWriter: try shot.dragURL() as NSURL)
                    let ratio = min(112 / shot.size.width, 78 / shot.size.height)
                    let w = shot.size.width * ratio, h = shot.size.height * ratio
                    let d = CGFloat(min(3,index))*4
                    item.setDraggingFrame(CGRect(x: pos.x-w/2+d, y: pos.y-h/2+d, width: w, height: h),
                                          contents: NSImage(cgImage: shot.image, size: CGSize(width: w,height: h)))
                    return item
                }
                guard !items.isEmpty else { return }
                NotchService.shared.fileDragChanged(true, internalDrag: true)
                beginDraggingSession(with: items, event: event, source: self).draggingFormation = .pile
            } catch { stack.feedback("PNG konnte nicht bereitgestellt werden") }
        }
        override func mouseUp(with event: NSEvent) {
            defer { start = nil; path = []; needsDisplay = true }
            guard let start, target == shot.id, bounds.width > 0, bounds.height > 0 else { return }
            if tool == .hand {
                switch role {
                case .canvas: stack.zoom(!stack.large)
                case .thumbnail: stack.choose(shot, flags: flags)
                case .handle: stack.feedback("Griff gedrückt halten und ziehen")
                }
                return
            }
            let end = local(event)
            let sx = shot.size.width / bounds.width, sy = shot.size.height / bounds.height
            let rect = CGRect(x:min(start.x,end.x)*sx, y:min(start.y,end.y)*sy,
                              width:abs(start.x-end.x)*sx, height:abs(start.y-end.y)*sy).integral
            let mark: ScreenshotSupport.Annotation
            if tool == .pen {
                guard path.count > 1 else { return }
                path.append(end)
                mark = .init(tool: .freehand, points: path.map { CGPoint(x:$0.x*sx, y:$0.y*sy) }, color: .red)
            } else {
                guard rect.width >= 2, rect.height >= 2 else { return }
                mark = .init(tool: tool == .blur ? .pixelate : .redact, rect: rect,
                             color: .black, blurLevel: 4, blurStyle: .blur)
            }
            if !shot.apply(shot.marks + [mark]) { stack.feedback("Bearbeitung fehlgeschlagen") }
            stack.objectWillChange.send()
        }
        override func draw(_ dirtyRect: NSRect) {
            guard let first = path.first, let last = path.last, path.count > 1, tool != .hand else { return }
            if tool == .pen {
                let line = NSBezierPath(); line.move(to:first)
                for p in path.dropFirst() { line.line(to:p) }
                line.lineCapStyle = .round; line.lineJoinStyle = .round
                line.lineWidth = 4 * shot.scale * bounds.width / shot.size.width
                NSColor.systemRed.setStroke(); line.stroke()
            } else {
                let r = CGRect(x:min(first.x,last.x), y:min(first.y,last.y),
                               width:abs(last.x-first.x), height:abs(last.y-first.y))
                (tool == .blur ? NSColor.systemBlue.withAlphaComponent(0.6) : NSColor.black).setFill()
                r.fill()
            }
        }
        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }
        func draggingSession(_ session: NSDraggingSession, movedTo screenPoint: NSPoint) {
            NotchService.shared.shelfDragMoved(to: screenPoint)
        }
        func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
            NotchService.shared.fileDragChanged(false, internalDrag: true)
        }
    }
}
#endif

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
    @State private var hint: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 7) {
            if let shot = stack.active {
                preview(shot)
                if stack.items.count > 1 { film }
                actions(shot)
                status(shot)
            } else {
                empty
            }
        }
        .frame(width: size.width, height: size.height)
        .onChange(of: stack.focus) { _,_ in hint = nil }
        .onChange(of: stack.selected.count) { _,_ in hint = nil }
        .alert("Aus dem Stapel entfernen?", isPresented: $confirmRemoval) {
            Button("Abbrechen", role: .cancel) {}
            Button("Entfernen", role: .destructive) { stack.remove() }
        } message: { Text("Ungesicherte Änderungen gehen verloren. Gesicherte Dateien bleiben erhalten.") }
    }

    private var empty: some View {
        HStack(spacing: 10) {
            Label("Stapel leer", systemImage: "photo.stack")
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
            Button { stack.importFiles() } label: {
                Label("Öffnen", systemImage: "folder").padding(.horizontal, 12).frame(height: 32)
                    .background(.white.opacity(0.10), in: Capsule())
            }.help("Bilder zum Stapel hinzufügen")
            Button { stack.capture() } label: {
                Label("Aufnehmen", systemImage: "camera.fill").fontWeight(.semibold)
                    .padding(.horizontal, 14).frame(height: 32)
                    .foregroundStyle(.black).background(.white, in: Capsule())
            }
            #if ISLAND_LAB
            Button { stack.samples() } label: { Image(systemName: "photo.badge.plus") }.help("Beispielbilder")
            #endif
        }
        .font(.system(size: 12, weight: .medium)).buttonStyle(.plain)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func status(_ shot: IslandShot) -> some View {
        HStack(spacing: 8) {
            Group {
                if !stack.message.isEmpty { Text(stack.message) }
                else if let hint { Text(hint) }
                else if count > 1 { Text("\(count) ausgewählt") }
                else if stack.tool == .blur { Text("Weichzeichnen · für sensible Daten schwärzen") }
                else if stack.tool == .mask { Text("Schwärzen · Rechteck aufziehen") }
                else if stack.tool == .pen { Text("Stift · Esc zurück zum Ziehen") }
                else if shot.saved { Label("Gesichert", systemImage: "checkmark") }
                else { Text(shot.source ?? "Temporär im Stapel") }
            }
            .foregroundStyle(.white.opacity(0.68))
            Spacer(minLength: 0)
            if stack.items.count > 1 {
                if stack.multiple || count > 1 {
                    if count < stack.items.count { Button("Alle") { stack.all() } }
                    Button("Fertig") { stack.single(shot) }
                } else {
                    Button { stack.multiple = true; stack.tool = .hand } label: {
                        Label("Auswählen", systemImage: "checkmark.circle")
                    }
                }
            }
        }
        .font(.system(size: 11, weight: .medium)).lineLimit(1).buttonStyle(.plain)
        .padding(.horizontal, 4).frame(height: 17)
    }

    private func preview(_ shot: IslandShot) -> some View {
        GeometryReader { proxy in
            let ratio = min(proxy.size.width / shot.size.width, proxy.size.height / shot.size.height)
            let bounds = CGSize(width: shot.size.width * ratio, height: shot.size.height * ratio)
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.045))
                    .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.white.opacity(0.08)) }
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
            }.frame(height: 45)
            .onChange(of: stack.focus, initial: true) { _, id in if let id { reader.scrollTo(id) } }
        }
    }

    private func hover(_ text: String, _ inside: Bool) {
        if inside { hint = text }
        else if hint == text { hint = nil }
    }

    private func icon(_ symbol: String, _ label: String, active: Bool = false,
                      enabled: Bool = true, caption: String? = nil,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 14, weight: .medium))
                if let caption, size.width >= 580 { Text(caption).font(.system(size: 12, weight: .medium)) }
            }
            .padding(.horizontal, caption != nil && size.width >= 580 ? 9 : 0)
            .frame(minWidth: 31, minHeight: 30)
            .foregroundStyle(active ? Color.black : Color.white.opacity(enabled ? 0.94 : 0.3))
            .background(active ? Color.white : Color.white.opacity(hint == label && enabled ? 0.15 : 0),
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).disabled(!enabled).help(label).accessibilityLabel(label)
        .accessibilityAddTraits(active ? .isSelected : [])
        .onHover { hover(label, $0) }
    }

    private func actions(_ shot: IslandShot) -> some View {
        HStack(spacing: 6) {
            if count == 1 {
                HStack(spacing: 1) {
                    icon("hand.raised", "Ziehen und vergrößern · V", active: stack.tool == .hand) { stack.use(.hand) }
                    icon("pencil.tip", "Zeichnen · P", active: stack.tool == .pen, caption: "Stift") { stack.use(.pen) }
                    icon("drop.halffull", "Weichzeichnen · B", active: stack.tool == .blur, caption: "Weichzeichnen") { stack.use(.blur) }
                    icon("eye.slash", "Deckend schwärzen · R", active: stack.tool == .mask, caption: "Schwärzen") { stack.use(.mask) }
                }
                .padding(3).background(.white.opacity(0.095), in: RoundedRectangle(cornerRadius: 12))
                icon("arrow.uturn.backward", "Rückgängig · ⌘Z", enabled: !shot.marks.isEmpty) { stack.undo() }
            } else {
                Button { stack.save(choose: true) } label: {
                    Label("In Ordner sichern …", systemImage: "folder").font(.system(size: 12, weight: .medium))
                }.buttonStyle(.plain)
            }
            Spacer(minLength: 0)
            if count == 1 {
                icon(stack.large ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                     stack.large ? "Verkleinern · Leertaste" : "Vergrößern · Leertaste") { stack.zoom(!stack.large) }
                icon("doc.on.doc", "Kopieren · ⌘C") { stack.copy() }
            }
            icon("square.and.arrow.down", "Sichern · ⌘S") { stack.save() }
            more(shot)
            grip(shot)
        }
        .frame(height: 36)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: stack.tool)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.10), value: hint)
    }

    private func grip(_ shot: IslandShot) -> some View {
        let tip = "Als PNG in eine andere App ziehen"
        return HStack(spacing: 6) {
            Image(systemName: "circle.grid.2x2.fill").font(.system(size: 10))
            if size.width >= 382 { Text(count > 1 ? "\(count) ziehen" : "Ziehen") }
        }
        .font(.system(size: 12, weight: .semibold)).lineLimit(1)
        .padding(.horizontal, 11).frame(height: 34)
        .background(.white.opacity(hint == tip ? 0.24 : 0.13), in: Capsule())
        .overlay { Capsule().strokeBorder(.white.opacity(0.10)) }
        .overlay { IslandPointer(shot: shot, role: .handle, stack: stack) }
        .onHover { hover(tip, $0) }.help(tip).accessibilityLabel(tip)
    }

    private func more(_ shot: IslandShot) -> some View {
        Menu {
            if count == 1 {
                Button("Im Editor öffnen", systemImage: "pencil.and.outline") {
                    NotchService.shared.collapse()
                    ScreenshotService.shared.openEditor(with: .init(image: shot.image, scale: shot.scale, anchorRect: .zero))
                }
                Button("In Ordner sichern …", systemImage: "folder") { stack.save(choose: true) }
            }
            Button("Bilder öffnen …", systemImage: "photo.on.rectangle") { stack.importFiles() }
            if count < stack.items.count { Button("Alle auswählen", systemImage: "checkmark.circle") { stack.all() } }
            Divider()
            Button("Aus Stapel entfernen …", systemImage: "trash", role: .destructive) { confirmRemoval = true }
        } label: {
            Image(systemName: "ellipsis").font(.system(size: 14, weight: .semibold)).frame(width: 26, height: 30)
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
        .help("Weitere Aktionen").accessibilityLabel("Weitere Aktionen")
        .onHover { hover("Weitere Aktionen", $0) }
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
                case .handle: stack.feedback("Gedrückt halten und ziehen")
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

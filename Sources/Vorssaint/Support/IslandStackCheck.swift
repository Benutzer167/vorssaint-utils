// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Island Capture contributors
#if ISLAND_LAB || ISLAND_FORK
import AppKit
import SwiftUI

extension IslandStack {
    static func check() {
        let stack = IslandStack()
        let image = sample(0, "Test")
        for _ in 0..<4 { stack.append(image, scale: 2, source: "Test") }
        stack.choose(stack.items[1], flags: .command)
        precondition(stack.selection.count == 2)
        stack.choose(stack.items[3], flags: .shift)
        precondition(stack.selection.count == 3)
        stack.all()
        precondition(stack.selection.count == 4)
        let shot = stack.items[0]
        let original = try! shot.png()
        let strokes = [100,102].map { y in
            ScreenshotSupport.Annotation(tool:.freehand, points:[CGPoint(x:20,y:y),CGPoint(x:200,y:y)])
        }
        precondition(shot.apply(strokes) && shot.marks.count == 2)
        let blur = ScreenshotSupport.Annotation(tool:.pixelate, rect:CGRect(x:20,y:60,width:600,height:230),blurLevel:4,blurStyle:.blur)
        precondition(shot.apply(strokes+[blur]))
        let blurred = try! shot.png()
        precondition(blurred != original)
        let mask = ScreenshotSupport.Annotation(tool:.redact,rect:CGRect(x:20,y:60,width:600,height:230),color:.black)
        precondition(shot.apply(strokes+[mask,blur]))
        let file = try! shot.dragURL()
        defer { try? FileManager.default.removeItem(at:file.deletingLastPathComponent()) }
        let bytes = try! Data(contentsOf:file)
        precondition(bytes != original && bytes != blurred)
        let bitmap = NSBitmapImageRep(data:bytes)!
        let color = bitmap.colorAt(x:50,y:80)!.usingColorSpace(.deviceRGB)!
        precondition(color.redComponent < 0.2 && color.alphaComponent == 1)
        let pb = NSPasteboard.withUniqueName()
        precondition(pb.writeObjects([file as NSURL]))
        precondition((pb.readObjects(forClasses:[NSURL.self]) as? [URL])?.first == file)
        pb.releaseGlobally()
        precondition(shot.apply([]))
        precondition(shot.image === image)
        if let location = ProcessInfo.processInfo.environment["ISLAND_TEST_PREVIEW"] {
            let model = IslandStack.shared
            for index in 0..<3 {
                model.append(sample(index, "Wochenübersicht"), scale: 2, source: nil)
            }
            let size = CGSize(width: 440, height: 309)
            let host = NSHostingView(rootView: IslandStackView(size: size)
                .environment(\.colorScheme, .dark).padding(18).background(Color.black))
            host.frame = CGRect(x: 0, y: 0, width: 476, height: 345)
            let window = NSWindow(contentRect:host.frame,styleMask:.borderless,backing:.buffered,defer:false)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            guard let bitmap = host.bitmapImageRepForCachingDisplay(in:host.bounds) else { fatalError() }
            host.cacheDisplay(in:host.bounds,to:bitmap)
            try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:location))
        }
        print("Island Capture OK: selection, pen, blur, mask, PNG drag file, private pasteboard, undo")
    }
}
#endif

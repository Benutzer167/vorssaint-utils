// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Island Capture contributors
import AppKit

let path = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: path, withIntermediateDirectories: true)
for points in [16,32,128,256,512] {
    for scale in [1,2] {
        let pixels = points * scale
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                     samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                     bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: image)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x: CGFloat(pixels)/1024, y: CGFloat(pixels)/1024)
        let base = NSBezierPath(roundedRect: NSRect(x:84,y:84,width:856,height:856), xRadius:198, yRadius:198)
        NSGradient(starting: NSColor(white:0.07,alpha:1), ending: NSColor(white:0.21,alpha:1))!.draw(in: base, angle:90)
        for (i,y) in [238,310,382].enumerated() {
            let d = CGFloat(60-30*i)
            NSColor(white:[0.36,0.65,0.98][i],alpha:1).setFill()
            NSBezierPath(roundedRect: NSRect(x:230+d,y:CGFloat(y),width:564-2*d,height:360),xRadius:72,yRadius:72).fill()
        }
        NSColor(white:0.1,alpha:1).setFill()
        NSBezierPath(roundedRect: NSRect(x:410,y:664,width:204,height:46),xRadius:23,yRadius:23).fill()
        NSGraphicsContext.restoreGraphicsState()
        let suffix = scale == 1 ? "" : "@2x"
        try image.representation(using: .png, properties: [:])!.write(to:path.appendingPathComponent("icon_\(points)x\(points)\(suffix).png"))
    }
}

// Puts the clips from tool/showcase_test.dart side by side in a GIF.
// Usage: swift tool/showcase.swift <folder of pictures> <output.gif>
import AppKit
import ImageIO
import UniformTypeIdentifiers

// The first picture of each clip, and how many it has.
let scenes = [[(0, 34), (34, 34), (68, 34)], [(102, 40), (142, 30), (172, 34)]]
let (phone, tall, gap) = (226.0, 502.0, 18.0)
let size = CGSize(width: phone * 3 + gap * 4, height: tall + gap * 2)
let folder = CommandLine.arguments[1]
let output = URL(fileURLWithPath: CommandLine.arguments[2])

let total = scenes.map { scene in scene.map { $0.1 }.max()! }.reduce(0, +)
let gif = CGImageDestinationCreateWithURL(
  output as CFURL, UTType.gif.identifier as CFString, total, nil)!
CGImageDestinationSetProperties(gif, [
  kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]
] as CFDictionary)

for scene in scenes {
  for frame in 0..<scene.map({ $0.1 }).max()! {
    let canvas = CGContext(
      data: nil, width: Int(size.width), height: Int(size.height),
      bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpace(name: CGColorSpace.sRGB)!,
      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    canvas.interpolationQuality = .high
    canvas.setFillColor(red: 0.14, green: 0.07, blue: 0.3, alpha: 1)
    canvas.fill(CGRect(origin: .zero, size: size))
    for (column, (first, count)) in scene.enumerated() {
      let number = String(format: "%04d", first + min(frame, count - 1))
      let file = URL(fileURLWithPath: "\(folder)/clip_\(number).png")
      let source = CGImageSourceCreateWithURL(file as CFURL, nil)!
      let picture = CGImageSourceCreateImageAtIndex(source, 0, nil)!
      let box = CGRect(
        x: gap + Double(column) * (phone + gap), y: gap,
        width: phone, height: tall)
      canvas.saveGState()
      canvas.addPath(CGPath(
        roundedRect: box, cornerWidth: 22, cornerHeight: 22, transform: nil))
      canvas.clip()
      canvas.draw(picture, in: box)
      canvas.restoreGState()
    }
    CGImageDestinationAddImage(gif, canvas.makeImage()!, [
      kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFUnclampedDelayTime: 0.05]
    ] as CFDictionary)
  }
}
guard CGImageDestinationFinalize(gif) else { fatalError("Could not save the GIF") }

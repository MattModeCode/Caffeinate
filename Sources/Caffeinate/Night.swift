import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(red: Double(rgb >> 16) / 255,
                  green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }
    static let peach = Color(0xFFB079)
    static let cream = Color(0xFFF2DD)
    static let muted = Color(0xC3BDD6)
    static let ink = Color(0x191728)
}

// The landscape is rendered once on a 180 × 90 pixel grid. The lights,
// reflections and smoke are blended over copies of it to make a looping clip.
struct Lake {
    var pixels = [UInt32](repeating: 0, count: 180 * 90)
    var seed: UInt32 = 42

    mutating func random(_ bound: Int) -> Int {
        seed = seed &* 1664525 &+ 1013904223
        return Int(seed >> 8) % bound
    }

    mutating func box(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ colour: UInt32) {
        guard w > 0, h > 0 else { return }
        for j in y..<(y+h) where (0..<90).contains(j) {
            for i in x..<(x+w) where (0..<180).contains(i) {
                pixels[j*180+i] = (0xFF000000 | colour).bigEndian
            }
        }
    }

    mutating func pine(_ x: Int, _ y: Int, _ h: Int, _ colour: UInt32) {
        box(x, y-h, max(1,h/17), h, colour)
        for j in 1..<h {
            let width = j * (5 + (j % max(3,h/5)) * 12 / max(3,h/5)) / 55
            box(x-width, y-h+j, width*2+1, 1, colour)
        }
    }

    // 12 seconds at 8 frames per second. Every motion below repeats within the loop.
    static let frameCount = 96

    func frame(_ index: Int) -> Lake {
        var lake = self
        let t = Double(index) / 8
        for (x,y) in [(21,29),(67,32),(89,22),(102,37),(156,21),(12,39)] {
            let v = (1 + sin(t * 2 * .pi / 3 + Double(x))) / 2
            lake.glow(x-1,y,3,1,v)
            lake.glow(x,y-1,1,3,v)
        }
        for i in 0..<4 {
            let j = (Int(t*5)+i*5)%20
            lake.glow(139+j/4+Int(sin(Double(j)*0.6)*2),33-j,2+j/6,3,0.54-Double(j)/40)
        }
        for i in 0..<8 {
            let x = (i%2 == 0 ? 40 : 122) + Int(sin(t * .pi / 3 + Double(i))*5)
            lake.glow(x,67+i*2,4+i%4,1,0.45)
        }
        return lake
    }

    // Blends cream over the pixels already there.
    mutating func glow(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ alpha: Double) {
        for j in y..<(y+h) where (0..<90).contains(j) {
            for i in x..<(x+w) where (0..<180).contains(i) {
                let old = UInt32(bigEndian: pixels[j*180+i])
                var mixed: UInt32 = 0xFF
                for shift: UInt32 in [16, 8, 0] {
                    let from = Double(old >> shift & 255), to = Double(0xFFF2DD >> shift & 255)
                    mixed = mixed << 8 | UInt32(from + (to - from) * alpha)
                }
                pixels[j*180+i] = mixed.bigEndian
            }
        }
    }

    mutating func draw() {
        let sky: [UInt32] = [
            0x1D1B35,0x211E40,0x27224B,0x302757,0x3B3067,0x4B387B,0x62458D,
            0x80529A,0xA25E9D,0xCC719E,0xED8895,0xFFA58A,0xFFC58C
        ]
        for (i, c) in sky.enumerated() { box(0, i*5, 180, 5, c) }
        for _ in 0..<95 {
            let x = random(180), y = random(47)
            if y < 19 && (x < 84 || x > 151) { continue }
            box(x, y, 1, 1, [0x8D78B1,0xC497CD,0xFFDCBE][random(3)])
        }
        for i in -8...8 {
            for j in -8...8 where i*i+j*j <= 66 && (i-4)*(i-4)+(j+3)*(j+3) > 58 {
                box(42+i, 36+j, 1, 1, 0xFFDFAB)
            }
        }
        for (x,y,w) in [(8,41,26),(54,45,26),(77,40,17),(132,34,29),(20,48,29),(89,49,26)] {
            box(x,y,w,1,0xEE91AE)
            for _ in 0..<6 {
                let h = random(4)+1
                box(x+random(w-7), y-h, random(8)+4, h, 0xA869A8)
            }
        }
        for x in 0..<180 {
            let y = 51 + Int(4*sin(Double(x)*0.13)+2*cos(Double(x)*0.33)) + random(2)
            box(x,y,1,67-y,0x705087)
            box(x,y+4,1,63-y,0x553E74)
        }
        for x in stride(from: 0, to: 180, by: 2) {
            pine(x,65,random(7)+5+Int(3*sin(Double(x)/11)),0x3B3161)
        }
        for y in 65..<90 {
            box(0,y,180,1,[0x886299,0x694F88,0x50427B,0x3F3665,0x30294E][(y-65)/5])
            for _ in 0..<10 { box(random(180),y,random(9)+1,1,0x443766) }
            box(40+random(9)-5,y,random(7)+1,1,y < 75 ? 0xF3A399 : 0xA46496)
            box(119+random(22),y,random(10)+1,1,y < 79 ? 0xDA797F : 0x864D79)
        }
        for x in stride(from: 88, to: 181, by: 4) {
            pine(x,67,random(13)+9+(x-88)/5,0x262344)
        }
        for y in 64...73 { box(103-(y-64)*2+random(3),y,96,1,0x201D39) }
        cabin()
        for (x,h) in [(1,52),(14,36),(25,24),(32,15),(159,43),(173,58),(181,44)] {
            pine(x,78,h,0x181831)
        }
        for x in 0..<180 {
            let edge = min(x,179-x)
            let y = min(89,71+edge/3+random(3))
            box(x,y,1,90-y,0x191728)
            if edge < 43 {
                box(x,y-random(5),1,6,0x191728)
                if random(4) == 0 { box(x,y-random(5),1,1,0xAE6282) }
            }
        }
    }

    var image: CGImage {
        let data = pixels.withUnsafeBytes { Data($0) }
        return CGImage(width: 180, height: 90, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: 720, space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue),
                       provider: CGDataProvider(data: data as CFData)!, decode: nil,
                       shouldInterpolate: false, intent: .defaultIntent)!
    }

    mutating func cabin() {
        box(106,51,46,19,0x442439)
        for y in stride(from: 54, to: 69, by: 3) { box(107,y,44,1,0x6E3947) }
        box(137,36,6,10,0x39213B)
        box(136,35,8,2,0x221B37)
        for j in 0...16 {
            box(120-j,37+j,22+2*j,1,0x211A36)
            box(120-j,37+j,2*j+1,1,0xBA5655)
            box(120-j,37+j,1,1,0xFFAE6A)
            box(120-j,38+j,2*j+1,1,0x45243D)
            box(123+j,38+j,19,1,j % 4 == 0 ? 0x5A3755 : 0x392647)
        }
        box(116,45,9,6,0x261B34)
        box(117,46,5,3,0xFFD076)
        box(118,49,3,1,0xFFAC54)
        box(122,47,2,1,0xFFCF71)
        box(119,43,1,2,0xFFDB97)
        box(122,42,1,2,0xFFDB97)
        box(103,53,55,2,0x251B32)
        for x in [109, 124, 138, 144] {
            box(x-1,56,7,10,0x2A1930)
            box(x,57,5,8,0xFF9851)
            box(x,58,5,5,0xFFDC83)
            box(x+2,57,1,8,0x9A4940)
            box(x,60,5,1,0x9A4940)
            box(x-1,65,7,1,0xDF7151)
        }
        box(116,55,7,14,0x241B2D)
        box(117,56,5,12,0xA94D3D)
        box(118,57,3,6,0xFFBA5B)
        box(117,69,6,1,0xFF9652)
        box(115,70,10,1,0xC26052)
        for x in stride(from: 105, through: 155, by: 5) { box(x,54,1,1,0xFFCA6A) }
    }
}

struct Night: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Scene(animated: !reduceMotion)
            .frame(width: 360, height: 180)
            .accessibilityHidden(true)
    }
}

// Core Animation plays the clip outside the app, so an open panel does no work per frame.
private struct Scene: NSViewRepresentable {
    let animated: Bool
    private static let lake: Lake = {
        var lake = Lake()
        lake.draw()
        return lake
    }()

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = CALayer()
        layer.magnificationFilter = .nearest
        layer.contents = Self.lake.frame(0).image
        view.layer = layer
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        view.layer?.removeAllAnimations()
        guard animated else { return }
        let clip = CAKeyframeAnimation(keyPath: "contents")
        clip.values = (0..<Lake.frameCount).map { Self.lake.frame($0).image }
        clip.calculationMode = .discrete
        clip.duration = Double(Lake.frameCount) / 8
        clip.repeatCount = .infinity
        clip.isRemovedOnCompletion = false
        clip.preferredFrameRateRange = CAFrameRateRange(minimum: 8, maximum: 8, preferred: 8)
        view.layer?.add(clip, forKey: nil)
    }
}

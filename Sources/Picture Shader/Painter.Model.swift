extension Painter {
    struct Model {
        let words: Shader.Buffer<SIMD4<Float>>
        let number: Int32
    }
}

extension Painter.Model {
    @inline(always)
    subscript(place: Int32) -> SIMD4<Float> { words[number &* 10 &+ place] }
}

extension Painter.Model {
    @inline(always)
    var tint: Painter.Pixel { Painter.Pixel(self[0]) }
    @inline(always)
    var tone: SIMD4<Float> { self[1] }
    @inline(always)
    var body: SIMD4<Float> { self[2] }
    @inline(always)
    var centre: SIMD4<Float> { self[3] }
    @inline(always)
    var tree: SIMD4<Float> { self[7] }
    @inline(always)
    var index: SIMD4<Float> { self[8] }
    @inline(always)
    var indices: Int32 { Painter.whole(self[9].x) }

    @inline(always)
    private func line(_ place: Int32, _ point: Vector<3, Float>) -> Float {
        let line = self[place]
        return line.x * point[0] + line.y * point[1] + line.z * point[2] + line.w * 1
    }

    @inline(always)
    func raster(_ point: Vector<3, Float>) -> Point<2, Float>? {
        let divisor = line(6, point)
        return divisor > 0 ? Point(x: line(4, point) / divisor, y: line(5, point) / divisor) : nil
    }

    @inline(always)
    func flat(_ point: Vector<3, Float>) -> Point<2, Float> { Point(x: line(4, point), y: line(5, point)) }

    @inline(always)
    func coated(_ pixel: Painter.Pixel, through: Float) -> Painter.Pixel {
        let alpha = self[0].w
        guard alpha > 0, through > 0 else { return pixel }
        let taken = alpha < 1 ? 1 - Shader.Math.exp(through * body.x) : 1
        return tint.composited(over: pixel, coverage: taken / alpha)
    }

    @inline(always)
    func adapted(_ read: Painter.Pixel) -> Painter.Pixel {
        let tone = tone
        var pixel = read
        if tone.x != 1 || tone.y != 1 {
            let luminance = pixel.color.red * 0.2126 + pixel.color.green * 0.7152 + pixel.color.blue * 0.0722
            let most = Swift.max(pixel.alpha, 0)
            pixel.color = pixel.color.map { Swift.min(Swift.max(tone.x * (luminance + ($0 - luminance) * tone.y), 0), most) }
        }
        guard tone.z > 0 else { return pixel }
        var place = SIMD4<Float>.zero
        if pixel.alpha > 0 {
            let color = pixel.color.map { Swift.min(Swift.max($0 / pixel.alpha, 0), 1) }
            place = Painter.oklab(color)
        }
        let portion = tone.z * (tone.w - place.x).magnitude
        guard portion > 0 else { return pixel }
        let linear = Bottosson.Oklab.linear(l: place.x + (tone.w - place.x) * portion, a: place.y, b: place.z)
        return Painter.Pixel(
            color: W3C.Compositing.Color(red: linear.red, green: linear.green, blue: linear.blue)
                .map { Swift.min(Swift.max($0, 0), 1) * pixel.alpha },
            alpha: pixel.alpha
        )
    }
}

extension Painter {
    @inline(always)
    static func oklab(_ color: W3C.Compositing.Color<Float>) -> SIMD4<Float> {
        @inline(always)
        func root(_ red: Float, _ green: Float, _ blue: Float) -> Float {
            Shader.Math.pow(Swift.max(red * color.red + green * color.green + blue * color.blue, 0), 1 / 3)
        }
        let l = root(0.4122214708, 0.5363325363, 0.0514459929)
        let m = root(0.2119034982, 0.6806995451, 0.1073969566)
        let s = root(0.0883024619, 0.2817188376, 0.6299787005)
        return SIMD4(
            0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
            0
        )
    }
}

import Raster

extension Painter {
    package typealias Pixel = W3C.Compositing.Premultiplied<Float>

    package struct Sheet {
        let pixels: Shader.Buffer<SIMD4<Float16>>
        let box: Painter.Box

        @inline(always)
        init(_ pixels: Shader.Buffer<SIMD4<Float16>>, _ box: Painter.Box) {
            self.pixels = pixels
            self.box = box
        }
    }
}

extension W3C.Compositing.Premultiplied where Scalar == Float {
    @inline(always)
    init(_ vector: SIMD4<Float>) {
        self.init(color: .init(red: vector.x, green: vector.y, blue: vector.z), alpha: vector.w)
    }

    @inline(always)
    init(_ vector: SIMD4<Float16>) {
        self.init(SIMD4<Float>(vector))
    }

    @inline(always)
    var vector: SIMD4<Float> { SIMD4(color.red, color.green, color.blue, alpha) }

    @inline(always)
    var half: SIMD4<Float16> { SIMD4<Float16>(vector) }

    @inline(always)
    var stored: Self { Self(half) }
}

extension Painter.Sheet {
    @inline(always)
    subscript(x: Int32, y: Int32) -> Painter.Pixel {
        box.contains(x, y) ? Painter.Pixel(pixels[box.index(x, y)]) : .transparent
    }

    @inline(always)
    subscript(within x: Int32, y: Int32) -> Painter.Pixel {
        get { Painter.Pixel(pixels[box.index(x, y)]) }
        nonmutating set { pixels[box.index(x, y)] = newValue.half }
    }

    @inline(always)
    func sample(_ x: Float, _ y: Float) -> Painter.Pixel {
        Painter.Pixel(Self.sample(pixels, box.left, box.top, box.right, box.bottom, x, y))
    }

    @inline(never)
    static func sample(
        _ pixels: Shader.Buffer<SIMD4<Float16>>,
        _ left: Int32,
        _ top: Int32,
        _ right: Int32,
        _ bottom: Int32,
        _ x: Float,
        _ y: Float
    ) -> SIMD4<Float> {
        guard x.isFinite, y.isFinite, right > left, bottom > top else { return .zero }
        let columns = right &- left
        let rows = bottom &- top
        return Painter.bilinear(x - Float(left) - 0.5, y - Float(top) - 0.5) { column, row in
            column >= 0 && column < columns && row >= 0 && row < rows ? Painter.Pixel(pixels[row &* columns &+ column]) : .transparent
        }
        .vector
    }
}

extension Painter {
    @inline(always)
    static func bilinear(_ across: Float, _ down: Float, _ value: (_ column: Int32, _ row: Int32) -> Pixel) -> Pixel {
        Raster<Pixel>.bilinear(
            across: across,
            down: down,
            value: { value(Int32(truncatingIfNeeded: $0), Int32(truncatingIfNeeded: $1)) },
            mixing: {
                $0.interpolated(to: $1, at: $2)
            }
        )
    }
}

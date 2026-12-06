import Attenuation
import Numeric
import Raster

extension Painter {
    /// Sprites' light added to what is behind at each pixel's centre, each sprite two rows: its centre in the raster
    /// from the area's corner, one over its radius and its profile, and its pixel.
    package struct Lit: Shader.Kernel {
        let stage: Painter.Stage
        let canvas: Painter.Canvas
        let sprites: Shader.Buffer<SIMD4<Float>>
        let offsets: Shader.Buffer<Int32>
        let numbers: Shader.Buffer<Int32>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            stage = Painter.Stage(arguments, 1)
            canvas = stage.canvas(arguments, 0, clip: 5)
            sprites = arguments[2]
            offsets = arguments[3]
            numbers = arguments[4]
        }
    }
}

extension Painter.Lit {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = stage.area.pixel(place) else { return }
        let tile = stage.tile(x, y)
        let linear = stage.linear
        let across = Float(Int32(bitPattern: place.column)) + 0.5
        let down = Float(Int32(bitPattern: place.row)) + 0.5
        var light = SIMD4<Float>.zero
        var at = offsets[tile]
        let end = offsets[tile &+ 1]
        while at < end {
            let sprite = numbers[at]
            at &+= 1
            let head = sprites[2 &* sprite]
            let right = across - head.x
            let below = down - head.y
            let u = (linear.x * right + linear.y * below) * head.z
            let v = (linear.z * right + linear.w * below) * head.z
            let squared = u * u + v * v
            guard squared < 1 else { continue }
            let rest = 1 - squared
            light += sprites[2 &* sprite &+ 1] * SIMD4(repeating: head.w != 0 ? rest * rest : 1)
        }
        guard light.x != 0 || light.y != 0 || light.z != 0 || light.w != 0 else { return }
        canvas.update(x, y) { old in
            var put = Painter.Pixel(light + old.vector)
            if put.alpha > 1 { put.alpha = 1 }
            return put
        }
    }
}

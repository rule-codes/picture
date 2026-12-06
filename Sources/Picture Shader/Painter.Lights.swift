extension Painter {
    /// A studio: its backdrop, and its lights of five vectors each.
    struct Lights {
        let stage: Painter.Stage
        let lights: Shader.Buffer<SIMD4<Float>>
    }
}

extension Painter.Lights {
    /// What a direction sees of the studio.
    @inline(always)
    func mirrored(_ direction: Vector<3, Float>) -> Painter.Pixel {
        @inline(always)
        func triple(_ vector: SIMD4<Float>) -> Vector<3, Float> { Vector([vector.x, vector.y, vector.z]) }
        let floor = stage.floor
        let horizon = stage.horizon
        var seen = Studio<3, Float>.Backdrop(floor: triple(floor), horizon: triple(horizon), ceiling: triple(stage.ceiling), band: floor.w)
            .radiance(toward: direction)
        let count = Int32(horizon.w)
        var number: Int32 = 0
        while number < count {
            let radiance = lights[5 &* number]
            let toward = lights[5 &* number &+ 1]
            let across = lights[5 &* number &+ 2]
            let up = lights[5 &* number &+ 3]
            let bars = lights[5 &* number &+ 4]
            number &+= 1
            let light = Studio<3, Float>.Light(
                radiance: triple(radiance),
                direction: Vector<3, Float>.Unit(_unchecked: triple(toward)),
                across: Vector<3, Float>.Unit(_unchecked: triple(across)),
                up: Vector<3, Float>.Unit(_unchecked: triple(up)),
                width: toward.w,
                height: across.w,
                softness: radiance.w
            )
            guard let place = light.place(toward: direction) else { continue }
            var share = light.coverage(at: place)
            guard share > 0 else { continue }
            if up.w != 0 {
                share *=
                    Studio<3, Float>.Light.Bars.opening(place.x, half: light.width, panes: bars.x, thickness: bars.z, softness: light.softness)
                    * Studio<3, Float>.Light.Bars.opening(place.y, half: light.height, panes: bars.y, thickness: bars.z, softness: light.softness)
            }
            if share > 0 { seen = seen.interpolated(to: light.radiance, at: share) }
        }
        return Painter.Pixel(color: .init(red: seen[0], green: seen[1], blue: seen[2]), alpha: 1)
    }
}

import Matrix

extension Painter {
    /// What up to four grains change at each pixel of a frame of raster space, a grain to a lane: the grain's
    /// amount times its noise there, before the pixel it changes is known. A renderer keeps the result in a
    /// texture, since it is the same for every picture that grains the same frame the same way.
    package struct Grit: Shader.Fragment {
        let frame: Painter.Box
        let map: Matrix<2, 3, Float>
        let shapes: Shader.Buffer<SIMD4<Float>>
        let seeds: Shader.Buffer<SIMD2<UInt64>>
        let count: Int32

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            frame = Painter.Box(arguments[0][0])
            map = Matrix<2, 3, Float>(arguments[1][0], arguments[2][0])
            shapes = arguments[3]
            seeds = arguments[4]
            count = arguments[5][0]
        }
    }
}

extension Painter.Grit {
    @inline(always)
    package func run(at point: SIMD2<Float>, _ handed: Shader.Handed) -> SIMD4<Float> {
        let x = frame.left &+ Int32(point.x.rounded(.down))
        let y = frame.top &+ Int32(point.y.rounded(.down))
        let centre = map.centre(x, y)
        // WHY: Each of up to four grains read at a place known beforehand.
        @inline(always)
        func change(_ which: Int32) -> Float {
            guard which < count else { return 0 }
            let shape = shapes[which]
            let seed = seeds[which]
            let share = Noise<2, Float>.Grain(seed: Threefry.Key(seed.x, seed.y)).share(at: Point(x: centre[0] / shape.x, y: centre[1] / shape.x))
            return shape.y * share
        }
        return SIMD4(change(0), change(1), change(2), change(3))
    }
}

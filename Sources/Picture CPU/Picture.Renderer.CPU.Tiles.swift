#if CPU
    import Picture

    extension Picture.Renderer.CPU {
        struct Tiles {
            let grid: Grid<Lit>
        }
    }

    extension Picture.Renderer.CPU.Tiles {
        var lists: [[Lit]] { grid.lists }

        init(_ sprites: Picture.Sprites, _ transform: Picture.Transform, over box: Picture.Renderer.CPU.Box) {
            var grid = Picture.Renderer.CPU.Grid<Lit>(box)
            for sprite in sprites.sprites where sprite.radius > 0 {
                let lit = Lit(x: sprite.center[0], y: sprite.center[1], radius: sprite.radius, reach: sprite.radius * sprite.radius, pixel: sprite.color.pixel)
                let square = Picture.Plane.Rectangle(
                    llx: .quantized(sprite.center[0] - sprite.radius),
                    lly: .quantized(sprite.center[1] - sprite.radius),
                    urx: .quantized(sprite.center[0] + sprite.radius),
                    ury: .quantized(sprite.center[1] + sprite.radius)
                )
                grid.add(lit, over: Picture.Renderer.CPU.Box(square, transform))
            }
            self.init(grid: grid)
        }

        static func light(_ list: UnsafeBufferPointer<Lit>, _ profile: Picture.Sprites.Profile, at x: Double, _ y: Double) -> Picture.Pixel {
            var total = Picture.Pixel.transparent
            for unsafe sprite in unsafe list {
                let across = x - sprite.x
                let down = y - sprite.y
                let squared = across * across + down * down
                guard squared < sprite.reach else { continue }
                let coverage = profile.coverage(at: Float(squared.squareRoot() / sprite.radius))
                total = sprite.pixel.composited(over: total, operator: .lighter, coverage: coverage)
            }
            return total
        }

        func tile(_ position: Int) -> Picture.Renderer.CPU.Box { grid.tile(position) }
    }
#endif

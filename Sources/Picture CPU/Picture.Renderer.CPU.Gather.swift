#if CPU
    import Picture

    extension Picture.Renderer.CPU {
        struct Gather {
            var sum: SIMD4<Float> = .zero
            var total: Double = 0
            var strongest: Double = 0
            var place: (x: Double, y: Double)?
            var main: Main?
            var leaves = 0
        }
    }

    extension Picture.Renderer.CPU.Gather {
        mutating func add(_ pixel: Picture.Pixel, weight: Double) {
            sum += Float(weight) * Picture.Renderer.CPU.components(pixel)
            total += weight
            leaves += 1
        }

        mutating func saw(_ at: (x: Double, y: Double), weight: Double) {
            guard weight > strongest else { return }
            strongest = weight
            place = at
        }

        var pixel: Picture.Pixel {
            let kept = total > 0 ? sum / Float(total) : sum
            return Picture.Glass.Shading.held(Picture.Pixel(color: .init(red: kept[0], green: kept[1], blue: kept[2]), alpha: kept[3]))
        }

        static func leaf(
            _ leaf: Picture.Glass.Trace.Leaf,
            read: (x: Double, y: Double)?,
            thickness: Double,
            shading: Picture.Glass.Shading,
            sample: (_ x: Double, _ y: Double) -> Picture.Pixel,
            into gather: inout Self
        ) {
            let read = read.flatMap { $0.x.isFinite && $0.y.isFinite ? $0 : nil }
            let share = read == nil ? 0 : Picture.Glass.Trace.behind(leaf.direction)
            var pixel = share < 1 ? shading.mirrored(toward: leaf.direction) : .transparent
            let coat = thickness > 0 ? leaf.length / thickness : 1
            if share > 0, let read {
                let mirror = pixel
                let seen = shading.adapted(sample(read.x, read.y))
                pixel = share < 1 ? pixel.interpolated(to: seen, at: Float(share)) : seen
                if leaf.weight * share > gather.strongest {
                    gather.main = Main(leaf: leaf, share: share, mirror: mirror, coat: coat)
                }
                gather.saw(read, weight: leaf.weight * share)
            }
            gather.add(shading.coated(pixel, through: coat), weight: leaf.weight)
        }

        func moved(
            to place: (x: Double, y: Double),
            shading: Picture.Glass.Shading,
            sample: (_ x: Double, _ y: Double) -> Picture.Pixel
        ) -> Picture.Pixel {
            guard let main, let old = self.place, total > 0 else { return pixel }
            func contribution(_ at: (x: Double, y: Double)) -> SIMD4<Float> {
                let seen = shading.adapted(sample(at.x, at.y))
                let mixed = main.share < 1 ? main.mirror.interpolated(to: seen, at: Float(main.share)) : seen
                return Float(main.leaf.weight) * Picture.Renderer.CPU.components(shading.coated(mixed, through: main.coat))
            }
            let kept = (sum - contribution(old) + contribution(place)) / Float(total)
            return Picture.Glass.Shading.held(Picture.Pixel(color: .init(red: kept[0], green: kept[1], blue: kept[2]), alpha: kept[3]))
        }
    }
#endif

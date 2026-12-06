import Matrix
import Numeric

extension Painter {
    /// A pane's glass over the picture as it stood before its shadows.
    package struct PaneGlazed: Shader.Kernel {
        let stage: Painter.Stage
        let canvas: Painter.Canvas
        let laid: Laid
        let model: Painter.Model
        let spectra: Painter.Spectra
        let lights: Painter.Lights
        let behind: Painter.Behind
        let visit: Painter.Box

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            stage = Painter.Stage(arguments, 1)
            canvas = stage.canvas(arguments, 0, clip: 9)
            laid = Laid(arguments, region: 2, 3)
            model = Painter.Model(words: arguments[4], number: 0)
            spectra = Painter.Spectra(indices: arguments[5], weights: arguments[6], counts: arguments[7])
            lights = Painter.Lights(stage: stage, lights: arguments[8])
            let sheet: Shader.Buffer<SIMD4<Float16>> = arguments[11]
            behind = Painter.Behind(
                before: Painter.Sheet(arguments[10], stage.beforeBox),
                first: sheet,
                second: sheet,
                third: sheet,
                fourth: sheet,
                levels: arguments[12]
            )
            visit = Painter.Box(arguments[13][0])
        }
    }
}

extension Painter.PaneGlazed {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = visit.pixel(place) else { return }
        let left = Float(x &- stage.area.left)
        let top = Float(y &- stage.area.top)
        let centre = laid.map(left + 0.5, top + 0.5)
        let region = laid.pane.region
        let shape = laid.pane.profile.values
        let whole = region.sample(centre[0], centre[1])
        let depth = -whole.distance * shape.w
        guard depth > -1.5 else { return }
        let samples: Int32 = depth < 1.5 ? 3 : depth < shape.y * shape.w * 0.4 ? 2 : 1
        canvas.update(x, y) { old in
            var sum = SIMD4<Float>.zero
            var number: Int32 = 0
            while number < samples &* samples {
                let across = (Float(number % samples) + 0.5) / Float(samples)
                let down = (Float(number / samples) + 0.5) / Float(samples)
                let point = laid.map(left + across, top + down)
                let sample = samples == 1 ? whole : region.sample(point[0], point[1])
                if samples > 1, sample.distance > 0 {
                    sum += old.vector
                } else {
                    sum += pixel(sample, point, Point(x: Float(x) + across, y: Float(y) + down)).vector
                }
                number &+= 1
            }
            return Painter.Pixel(sum / SIMD4(repeating: Float(samples &* samples)))
        }
    }

    /// The glass's pixel at a point of the pane.
    @inline(always)
    private func pixel(_ sample: Painter.Region.Sample, _ at: Point<2, Float>, _ point: Point<2, Float>) -> Painter.Pixel {
        let pane = laid.pane
        let normal = pane.profile.normal(sample)
        let frosting = Swift.min(Swift.max(abs(normal[2]), 0), 1).squareRoot()
        guard model.body.y != 0 else {
            return Painter.bent(model, stage, behind, level: 0, frosting: frosting, normal: normal, point)
        }
        let entry = Vector<3, Float>([at[0], -at[1], pane.profile.height(-sample.distance)])
        let seeing = Painter.Seeing(
            behind: behind,
            lights: lights,
            model: model,
            level: 0,
            frosting: frosting,
            point: point,
            own: model.flat(entry)
        )
        let least = model.tree.z
        return spectra.pixel(seeing, entering: .init(origin: entry, direction: Vector([0, 0, -1])), normal: normal) { ray in
            pane.next(least: least, ray)
        }
    }
}

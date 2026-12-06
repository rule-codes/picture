#if WebGPU
    import Picture
    import Picture_CPU
    import Picture_Sample
    import Picture_WebGPU

    /// The pictures of `Picture.Sample` drawn by `Picture.Renderer.cpu` and by a `Picture.Renderer.WebGPU.Context`
    /// in one WebAssembly module, and compared once the GPU's pixels are read back.
    final class Fixture {
        var context: Picture.Renderer.WebGPU.Context
        /// The pictures sent to the GPU whose pixels have not come back.
        var waiting = 0
        var failed = 0
        var passed = 0
        /// How far the GPU's coverage of a shape lies from the CPU's at worst, over every paint held so far.
        var apart: Float = 0
        var held = 0

        init?() {
            guard let context = Picture.Renderer.WebGPU.Context() else { return nil }
            self.context = context
        }
    }

    extension Fixture {
        // The one fixture of the module.
        // SAFETY: a WebAssembly module in a page runs on one thread, so nothing reaches the fixture from another.
        nonisolated(unsafe) static let shared = Fixture()

        static let side: Cardinal = 40
        /// How far the GPU's coverage of a pixel may lie from the CPU's: a level of 255.
        static let share: Float = 1.0 / 255

        /// The CPU's raster of a picture over a background, cream unless another is given.
        static func expected(_ picture: Picture, over background: Picture.Pixel = Picture.Sample.cream.pixel) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
            var raster = Raster<Picture.Pixel>(width: side, height: side, repeating: background)
            try Picture.Renderer.cpu.render(picture, into: &raster)
            return raster
        }

        func fail(_ name: String, _ why: String) {
            failed += 1
            print("FAIL \(name): \(why)")
        }

        /// Draws a picture with both renderers and holds the GPU's working pixels, once read back, to a measure.
        func hold(
            _ name: String,
            _ picture: Picture,
            over background: Picture.Pixel = Picture.Sample.cream.pixel,
            to measure: @escaping @Sendable (Raster<Picture.Pixel>, Raster<Picture.Pixel>) -> String?
        ) {
            do throws(Picture.Renderer.Error) {
                let expected = try Self.expected(picture, over: background)
                waiting += 1
                try context.render(picture, width: Self.side, height: Self.side, over: background) { raster in
                    guard let fixture = unsafe Fixture.shared else { return }
                    fixture.waiting -= 1
                    guard let raster else { return fixture.fail(name, "the pixels could not be read back") }
                    if let why = measure(expected, raster) { fixture.fail(name, why) } else { fixture.passed += 1 }
                }
            } catch {
                fail(name, "\(error)")
            }
        }

        /// Draws a picture with both renderers and holds the pixels the GPU encodes to the CPU's, encoded.
        func encode(_ name: String, _ picture: Picture) {
            do throws(Picture.Renderer.Error) {
                let expected = try Self.expected(picture).pixels.map { Pixel::Pixel.BGRA($0) }
                waiting += 1
                try context.encode(picture, width: Self.side, height: Self.side, over: Picture.Sample.cream.pixel) { raster in
                    guard let fixture = unsafe Fixture.shared else { return }
                    fixture.waiting -= 1
                    guard let raster else { return fixture.fail(name, "the pixels could not be read back") }
                    var worst = 0
                    var beyond = 0
                    for (e, f) in zip(expected, raster.pixels) {
                        let apart = Swift.max(abs(Int(e.red) - Int(f.red)), abs(Int(e.green) - Int(f.green)), abs(Int(e.blue) - Int(f.blue)), abs(Int(e.alpha) - Int(f.alpha)))
                        worst = Swift.max(worst, apart)
                        if apart > 1 { beyond += 1 }
                    }
                    if worst <= 2, beyond * 1000 <= expected.count { fixture.passed += 1 } else { fixture.fail(name, "encoded \(worst) levels apart, \(beyond) pixels beyond one") }
                }
            } catch {
                fail(name, "\(error)")
            }
        }

        /// Sends pixels the whole way a drawn picture goes on the GPU, through two textures and a drawing, and holds
        /// what comes back to what the same steps give on the CPU: the pixels themselves, or each the mean of two
        /// neighbours in a row where the drawing reads half a pixel to the right.
        func carry(_ name: String, by offset: SIMD2<Float>) {
            let side = Int(clamping: Self.side)
            let pixels = (0..<side * side).map { index -> Picture.Pixel in
                let alpha = Float(index % side + 1) / Float(side)
                return Picture.Pixel(color: .init(red: alpha * Float(index / side) / Float(side), green: alpha * 0.25, blue: alpha), alpha: alpha)
            }
            func half(_ value: Float) -> Float { Float(Float16(value)) }
            func expected(_ index: Int) -> SIMD4<Float> {
                let column = index % side
                let here = pixels[index].lanes
                guard offset.x != 0 else { return here }
                let next = pixels[index - column + Swift.min(column + 1, side - 1)].lanes
                return (SIMD4(half(here.x), half(here.y), half(here.z), half(here.w)) + SIMD4(half(next.x), half(next.y), half(next.z), half(next.w))) / 2
            }
            let wanted = pixels.indices.map(expected)
            do throws(Picture.Renderer.Error) {
                waiting += 1
                try context.carried(pixels, width: side, height: side, by: offset) { landed in
                    guard let fixture = unsafe Fixture.shared else { return }
                    fixture.waiting -= 1
                    guard let landed, landed.count == side * side else { return fixture.fail(name, "the pixels could not be read back") }
                    var worst: Float = 0
                    for (index, pixel) in landed.enumerated() {
                        let apart = pixel.lanes - wanted[index]
                        worst = Swift.max(worst, abs(apart.x), abs(apart.y), abs(apart.z), abs(apart.w))
                    }
                    if worst <= 1.0 / 1024 { fixture.passed += 1 } else { fixture.fail(name, "\(worst) apart at worst") }
                }
            } catch {
                waiting -= 1
                fail(name, "\(error)")
            }
        }

        /// Holds the coverage the GPU works out for every shape of a picture, an edge to a rectangle, to what the
        /// renderer in pure Swift works out.
        func cover(_ name: String, _ picture: Picture) {
            do throws(Picture.Renderer.Error) {
                waiting += 1
                try context.covering(picture, width: Int(clamping: Self.side), height: Int(clamping: Self.side)) { landed in
                    guard let fixture = unsafe Fixture.shared else { return }
                    fixture.waiting -= 1
                    guard let landed else { return fixture.fail(name, "the pixels could not be read back") }
                    fixture.apart = Swift.max(fixture.apart, landed.worst)
                    fixture.held += landed.held
                    if landed.worst <= Fixture.share { fixture.passed += 1 } else { fixture.fail(name, "coverage \(landed.worst) apart at worst") }
                }
            } catch .unsupported {
                waiting -= 1
            } catch {
                waiting -= 1
                fail(name, "\(error)")
            }
        }

        /// Sends every picture to the GPU.
        func run() {
            carry("carried through textures", by: .zero)
            carry("carried and read between pixels", by: SIMD2(0.5, 0))
            for (name, picture, _) in Picture.Sample.ported { cover("coverage of \(name)", picture) }
            for (name, picture) in Picture.Sample.strokes { cover("coverage of stroke \(name)", picture) }
            for (name, picture, tolerance) in Picture.Sample.ported {
                hold(name, picture) { cpu, gpu in
                    let distance = Picture.Sample.distance(cpu, gpu)
                    let agreement = Picture.Sample.agree(cpu, gpu)
                    return agreement.agree || distance <= tolerance ? nil : "\(agreement.worst) levels apart, \(agreement.beyond) pixels beyond one; differs by \(distance)"
                }
            }
            for (name, picture) in Picture.Sample.strokes {
                hold("stroke \(name)", picture) { cpu, gpu in
                    func apart(_ p: Picture.Pixel, _ q: Picture.Pixel) -> Float {
                        Swift.max(abs(p.color.red - q.color.red), abs(p.color.green - q.color.green), abs(p.color.blue - q.color.blue), abs(p.alpha - q.alpha))
                    }
                    let differing = zip(cpu.pixels, gpu.pixels).filter { apart($0, $1) > 1e-2 }.count
                    let far = zip(cpu.pixels, gpu.pixels).filter { apart($0, $1) > 0.1 }.count
                    let distance = Picture.Sample.distance(cpu, gpu)
                    guard differing * 25 <= cpu.pixels.count, far * 200 <= cpu.pixels.count, distance <= 0.25 else {
                        return "\(differing) pixels differ, \(far) by more than a tenth; differs by \(distance)"
                    }
                    return nil
                }
            }
            for (name, picture) in Picture.Sample.shown {
                hold("part \(name)", picture) { cpu, gpu in
                    let agreement = Picture.Sample.agree(cpu, gpu)
                    return agreement.agree ? nil : "\(agreement.worst) levels apart, \(agreement.beyond) pixels beyond one"
                }
            }
            // A part two pictures in a row show is kept on the heap: the second and third draw read the kept sheet.
            for turn in ["again", "a third time"] {
                for (name, picture) in Picture.Sample.shown.suffix(2) {
                    hold("part \(name), \(turn)", picture) { cpu, gpu in
                        let agreement = Picture.Sample.agree(cpu, gpu)
                        return agreement.agree ? nil : "\(agreement.worst) levels apart, \(agreement.beyond) pixels beyond one"
                    }
                }
            }
            for (name, picture, beyond) in Picture.Sample.grained {
                hold("toned \(name)", picture) { cpu, gpu in
                    let agreement = Picture.Sample.agree(cpu, gpu)
                    return agreement.agree || agreement.beyond <= beyond ? nil : "\(agreement.worst) levels apart, \(agreement.beyond) pixels beyond one"
                }
            }
            for (name, picture, _) in Picture.Sample.ported.prefix(4) { encode("encoded \(name)", picture) }
            // An encoded picture's canvas stays in a texture: the part kept for the next picture is drawn without it.
            if let (name, picture) = Picture.Sample.shown.first {
                for turn in ["", ", again"] { encode("encoded part \(name)\(turn)", picture) }
            }
            // Over nothing, as a canvas the page shows through is drawn: the alpha is held with the colours.
            for (name, picture, beyond) in Picture.Sample.grained {
                hold("over nothing, \(name)", picture, over: .transparent) { cpu, gpu in
                    let agreement = Picture.Sample.agree(cpu, gpu)
                    return agreement.agree || agreement.beyond <= beyond ? nil : "\(agreement.worst) levels apart, \(agreement.beyond) pixels beyond one"
                }
            }
            for (name, picture, _) in Picture.Sample.ported.suffix(13) {
                hold("over nothing, \(name)", Picture(picture.elements.suffix(1)), over: .transparent) { cpu, gpu in
                    let agreement = Picture.Sample.agree(cpu, gpu)
                    return agreement.agree ? nil : "\(agreement.worst) levels apart, \(agreement.beyond) pixels beyond one"
                }
            }
            // The control: a picture held to the CPU's raster of another must not agree, or the measures hold nothing.
            do throws(Picture.Renderer.Error) {
                let other = try Self.expected(Picture.Sample.ported[1].picture)
                hold("control", Picture.Sample.ported[0].picture) { _, gpu in
                    Picture.Sample.agree(other, gpu).agree ? "a picture agreed with the CPU's raster of another" : nil
                }
            } catch {
                fail("control", "the CPU did not draw the other picture: \(error)")
            }
            print("kernels: \(context.kernels.joined(separator: " "))")
        }
    }

    #if os(WASI)
        /// Sends every picture to the GPU; zero where the module has no context.
        @_expose(wasm, "picture_webgpu_fixture_run")
        @_cdecl("picture_webgpu_fixture_run")
        public func run() -> Int32 {
            guard let fixture = unsafe Fixture.shared else { return 0 }
            fixture.run()
            return 1
        }

        /// The pictures whose pixels have not come back yet.
        @_expose(wasm, "picture_webgpu_fixture_waiting")
        @_cdecl("picture_webgpu_fixture_waiting")
        public func waiting() -> Int32 { Int32(unsafe Fixture.shared?.waiting ?? 0) }

        /// The pictures that did not agree, or -1 where the module has no context.
        @_expose(wasm, "picture_webgpu_fixture_failed")
        @_cdecl("picture_webgpu_fixture_failed")
        public func failed() -> Int32 {
            guard let fixture = unsafe Fixture.shared else { return -1 }
            print("coverage of \(fixture.held) paints \(fixture.apart) apart at worst")
            print("\(fixture.passed) passed, \(fixture.failed) failed")
            return Int32(fixture.failed)
        }
    #endif
#endif

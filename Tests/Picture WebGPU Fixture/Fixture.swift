#if WebGPU
    import Picture
    import Picture_CPU
    import Picture_Sample
    import Picture_WebGPU
    import Synchronization

    struct Fixture: ~Copyable {
        var context: Picture.Renderer.WebGPU.Context

        init?() {
            guard let context = Picture.Renderer.WebGPU.Context() else { return nil }
            self.context = context
        }
    }

    extension Fixture {
        static let side: Cardinal = 40
        static let share: Float = 1.0 / 255

        static func expected(_ picture: Picture, over background: Picture.Pixel = Picture.Sample.cream.pixel) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
            var raster = try Raster<Picture.Pixel>(width: side, height: side, over: background)
            try Picture.Renderer.cpu.render(picture, into: &raster)
            return raster
        }

        static func fail(_ name: String, _ why: String) {
            Tally.shared.withLock { $0.failed += 1 }
            print("FAIL \(name): \(why)")
        }

        static func pass() { Tally.shared.withLock { $0.passed += 1 } }

        static func wait(_ more: Int) { Tally.shared.withLock { $0.waiting += more } }

        mutating func hold(
            _ name: String,
            _ picture: Picture,
            over background: Picture.Pixel = Picture.Sample.cream.pixel,
            to measure: @escaping @Sendable (Raster<Picture.Pixel>, Raster<Picture.Pixel>) -> String?
        ) {
            do throws(Picture.Renderer.Error) {
                let expected = try Self.expected(picture, over: background)
                Self.wait(1)
                try context.render(picture, width: Self.side, height: Self.side, over: background) { raster in
                    Self.wait(-1)
                    guard let raster else { return Self.fail(name, "the pixels could not be read back") }
                    if let why = measure(expected, raster) { Self.fail(name, why) } else { Self.pass() }
                }
            } catch {
                Self.fail(name, "\(error)")
            }
        }

        mutating func encode(_ name: String, _ picture: Picture) {
            do throws(Picture.Renderer.Error) {
                let expected = try Self.expected(picture).pixels.map { Pixel::Pixel.BGRA($0) }
                Self.wait(1)
                try context.encode(picture, width: Self.side, height: Self.side, over: Picture.Sample.cream.pixel) { raster in
                    Self.wait(-1)
                    guard let raster else { return Self.fail(name, "the pixels could not be read back") }
                    var worst = 0
                    var beyond = 0
                    for (e, f) in zip(expected, raster.pixels) {
                        let apart = Swift.max(abs(Int(e.red) - Int(f.red)), abs(Int(e.green) - Int(f.green)), abs(Int(e.blue) - Int(f.blue)), abs(Int(e.alpha) - Int(f.alpha)))
                        worst = Swift.max(worst, apart)
                        if apart > 1 { beyond += 1 }
                    }
                    if worst <= 2, beyond * 1000 <= expected.count { Self.pass() } else { Self.fail(name, "encoded \(worst) levels apart, \(beyond) pixels beyond one") }
                }
            } catch {
                Self.fail(name, "\(error)")
            }
        }

        mutating func carry(_ name: String, by offset: SIMD2<Float>) {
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
                Self.wait(1)
                try context.carried(pixels, width: side, height: side, by: offset) { landed in
                    Self.wait(-1)
                    guard let landed, landed.count == side * side else { return Self.fail(name, "the pixels could not be read back") }
                    var worst: Float = 0
                    for (index, pixel) in landed.enumerated() {
                        let apart = pixel.lanes - wanted[index]
                        worst = Swift.max(worst, abs(apart.x), abs(apart.y), abs(apart.z), abs(apart.w))
                    }
                    if worst <= 1.0 / 1024 { Self.pass() } else { Self.fail(name, "\(worst) apart at worst") }
                }
            } catch {
                Self.wait(-1)
                Self.fail(name, "\(error)")
            }
        }

        mutating func cover(_ name: String, _ picture: Picture) {
            do throws(Picture.Renderer.Error) {
                Self.wait(1)
                try context.covering(picture, width: Int(clamping: Self.side), height: Int(clamping: Self.side)) { landed in
                    Self.wait(-1)
                    guard let landed else { return Self.fail(name, "the pixels could not be read back") }
                    Tally.shared.withLock { tally in
                        tally.apart = Swift.max(tally.apart, landed.worst)
                        tally.held += landed.held
                    }
                    if landed.worst <= Self.share { Self.pass() } else { Self.fail(name, "coverage \(landed.worst) apart at worst") }
                }
            } catch .unsupported {
                Self.wait(-1)
            } catch {
                Self.wait(-1)
                Self.fail(name, "\(error)")
            }
        }

        mutating func run() {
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
            if let (name, picture) = Picture.Sample.shown.first {
                for turn in ["", ", again"] { encode("encoded part \(name)\(turn)", picture) }
            }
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
            do throws(Picture.Renderer.Error) {
                let other = try Self.expected(Picture.Sample.ported[1].picture)
                hold("control", Picture.Sample.ported[0].picture) { _, gpu in
                    Picture.Sample.agree(other, gpu).agree ? "a picture agreed with the CPU's raster of another" : nil
                }
            } catch {
                Self.fail("control", "the CPU did not draw the other picture: \(error)")
            }
            for (name, picture) in Picture.Sample.combined {
                hold("combined \(name)", picture) { cpu, gpu in
                    let agreement = Picture.Sample.agree(cpu, gpu)
                    return agreement.agree ? nil : "\(agreement.worst) levels apart, \(agreement.beyond) pixels beyond one"
                }
                encode("combined, encoded \(name)", picture)
                cover("combined, coverage of \(name)", picture)
            }
            print("kernels: \(context.kernels.joined(separator: " "))")
        }
    }

    #if os(WASI)
        @_expose(wasm, "picture_webgpu_fixture_run")
        @_cdecl("picture_webgpu_fixture_run")
        public func run() -> Int32 {
            guard var fixture = Fixture() else { return 0 }
            fixture.run()
            return 1
        }

        @_expose(wasm, "picture_webgpu_fixture_waiting")
        @_cdecl("picture_webgpu_fixture_waiting")
        public func waiting() -> Int32 { Fixture.Tally.shared.withLock { Int32($0.waiting) } }

        @_expose(wasm, "picture_webgpu_fixture_failed")
        @_cdecl("picture_webgpu_fixture_failed")
        public func failed() -> Int32 {
            let tally = Fixture.Tally.shared.withLock { $0 }
            print("coverage of \(tally.held) paints \(tally.apart) apart at worst")
            print("\(tally.passed) passed, \(tally.failed) failed")
            return Int32(tally.failed)
        }
    #endif
#endif

#if Metal && canImport(Metal)
    import Cache
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal {
        struct Stores: ~Copyable {
            var cache: Picture.Renderer.CPU.Cache
            var left: [Picture.Renderer.Metal.Fallback] = []
            var prepared: [Outlines.Key: Outlines.Outline] = [:]
            var pool = Shader.Metal.Pool()
            var outlines = Outlines()
            var sheets = Sheets()
            var images = Images()
            var flights: [UInt64: Flight] = [:]
            var next: UInt64 = 1
            var turn = 0

            init(keeping pixels: Int = 0, among owners: Int = 1) {
                self.cache = Picture.Renderer.CPU.Cache(bound: pixels)
                self.sheets = Sheets(bound: (1 << 30) / Swift.max(owners, 1))
                self.images = Images(bound: (1 << 30) / Swift.max(owners, 1))
            }
        }
    }

    extension Picture.Renderer.Metal.Stores {
        var flying: Int { flights.values.reduce(images.released) { $0 + $1.bytes } }
    }

    extension Picture.Renderer.Metal.Stores {
        mutating func found(_ keys: Picture.Renderer.Metal.Outlines.Keys) -> Picture.Renderer.Metal.Outlines.Found {
            Picture.Renderer.Metal.Outlines.Found(
                fill: outlines.found(keys.fill),
                rings: keys.rings.flatMap { prepared[$0] } ?? outlines.found(keys.rings),
                stroke: outlines.found(keys.stroke),
                pieces: keys.pieces.flatMap { prepared[$0] } ?? outlines.found(keys.pieces)
            )
        }

        @discardableResult
        mutating func land(_ number: UInt64, failure: Picture.Renderer.Error.Device?, reading: Bool = true) -> Landed? {
            guard let flight = flights.removeValue(forKey: number) else { return nil }
            let completed = failure == nil
            for buffer in flight.returning { pool.give(Shader.Metal.Pool.Sheet(buffer: buffer)) }
            images.finished(flight.reading, &pool)
            if completed {
                for (key, kept) in flight.drawn { sheets.keep(kept, key) }
            }
            switch flight.reply {
            case .render(let canvas):
                if completed, !reading {
                    let stored = canvas.stored
                    pool.give(Shader.Metal.Pool.Sheet(buffer: canvas.buffer))
                    return .stored(canvas.box, stored)
                }
                let pixels = completed ? canvas.pixels : nil
                pool.give(Shader.Metal.Pool.Sheet(buffer: canvas.buffer))
                guard let pixels else { return nil }
                do throws(Picture.Renderer.Error) {
                    return .render(try Picture.Renderer.CPU.Canvas(box: canvas.box, pixels: pixels).raster)
                } catch {
                    return nil
                }

            case .encode(let canvas, let encoded, let width, let height):
                let pixels = completed ? encoded.pixels(canvas.box.area) : nil
                pool.give(Shader.Metal.Pool.Sheet(buffer: canvas.buffer))
                pool.give(Shader.Metal.Pool.Sheet(buffer: encoded.buffer))
                guard let pixels else { return nil }
                do throws(Raster<Pixel::Pixel.BGRA>.Error) {
                    return .encode(try Raster(width: width, height: height, pixels: pixels))
                } catch {
                    return nil
                }

            case nil:
                return nil
            }
        }

        mutating func settle(giving number: UInt64) throws(Picture.Renderer.Error) -> Landed? {
            var given: Landed?
            var failed: Picture.Renderer.Error.Device?
            for flight in flights.keys.sorted() {
                guard let finish = flights[flight]?.finish else { continue }
                let failure = finish.wait()
                failed = failed ?? failure
                let landed = land(flight, failure: failure)
                if flight == number { given = landed }
            }
            if let failed { throw .device(failed) }
            return given
        }

        mutating func finished(reading: [Int]) {
            images.finished(reading, &pool)
        }
    }
#endif

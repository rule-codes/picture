#if Metal && canImport(Metal)
    import Cache
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal {
        /// Everything a context keeps from one picture to the next, and the commands it has sent and not yet seen
        /// finish: held by its one owner, the task that draws through the context, and lent whole to the picture
        /// it draws, which gives it back when the picture's commands are sent.
        struct Stores: ~Copyable {
            /// The images the GPU does not draw itself, kept as the renderer in pure Swift draws them.
            var cache: Picture.Renderer.CPU.Cache
            /// The parts left to the renderer in pure Swift since they were last taken, in the order they were met.
            var left: [Picture.Renderer.Metal.Fallback] = []
            /// The outlines worked out ahead for the picture being drawn, which depend on no canvas: looked in
            /// before the kept ones, and let go of with the picture.
            var prepared: [Outlines.Key: Outlines.Outline] = [:]
            var pool = Shader.Metal.Pool()
            var outlines = Outlines()
            var sheets = Sheets()
            var images = Images()
            /// The sets of commands sent and not yet finished, by their number.
            var flights: [UInt64: Flight] = [:]
            /// The number of the next set of commands sent.
            var next: UInt64 = 1
            /// The queue the next picture's commands go to, in turn.
            var turn = 0

            init(keeping pixels: Int = 0) {
                self.cache = Picture.Renderer.CPU.Cache(bound: pixels)
            }
        }
    }

    extension Picture.Renderer.Metal.Stores {
        /// The bytes that come free as the sets in flight finish: what they hold themselves, and the parts' sheets
        /// the store has let go of and they read.
        var flying: Int { flights.values.reduce(images.released) { $0 + $1.bytes } }
    }

    extension Picture.Renderer.Metal.Stores {
        /// The outlines found for a shape's keys: those that depend on no canvas among what was worked out ahead
        /// for this picture first, and all of them among the kept ones.
        mutating func found(_ keys: Picture.Renderer.Metal.Outlines.Keys) -> Picture.Renderer.Metal.Outlines.Found {
            Picture.Renderer.Metal.Outlines.Found(
                fill: outlines.found(keys.fill),
                rings: keys.rings.flatMap { prepared[$0] } ?? outlines.found(keys.rings),
                stroke: outlines.found(keys.stroke),
                pieces: keys.pieces.flatMap { prepared[$0] } ?? outlines.found(keys.pieces)
            )
        }

        /// What becomes of a set of commands once the GPU has finished them, with why they failed if they did: the
        /// buffers they retired go back to the pool, the sheets they read are counted as no longer read, the layers'
        /// sheets they drew are kept, and a picture drawn into a raster is read back and given; nil for commands
        /// that drew none, that did not complete, or that are not in flight. With `reading` false a picture's
        /// working pixels are given as the GPU holds them, copied out, for its caller to make working pixels of
        /// elsewhere.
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
                let raster = completed ? Picture.Renderer.CPU.Canvas(box: canvas.box, pixels: canvas.pixels).raster : nil
                pool.give(Shader.Metal.Pool.Sheet(buffer: canvas.buffer))
                return raster.map(Landed.render)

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

        /// Waits, on the calling thread, for the GPU to finish every set of commands in flight, in the order they
        /// were sent, and lands each; it gives what the set numbered `number` left.
        /// The first set that failed fails them all.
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

        /// Counts commands that read kept parts' sheets as finished with them, or as never sent.
        mutating func finished(reading: [Int]) {
            images.finished(reading, &pool)
        }
    }
#endif

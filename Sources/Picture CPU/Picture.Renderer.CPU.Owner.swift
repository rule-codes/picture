#if CPU && Drawing
    import Picture
    import Picture_Drawing

    extension Picture.Renderer.CPU {
        actor Owner {
            var cache: Cache
            var turns: (next: UInt64, serving: UInt64) = (0, 0)
            var waiting: [UInt64: CheckedContinuation<Void, Never>] = [:]

            init(bound: Int) {
                self.cache = Cache(bound: bound)
            }
        }
    }

    extension Picture.Renderer.CPU.Owner {
        func frame(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel,
            as form: Picture.Drawing.Form
        ) async throws(Picture.Renderer.Error) -> Picture.Drawing.Frame {
            let turn = turns.next
            turns.next &+= 1
            if turns.serving != turn {
                await withCheckedContinuation { waiting[turn] = $0 }
            }
            var failure: Picture.Renderer.Error?
            do throws(Picture.Renderer.Error) {
                try await keep(picture)
            } catch {
                failure = error
            }
            turns.serving &+= 1
            waiting.removeValue(forKey: turns.serving)?.resume()
            if let failure { throw failure }
            return try await Self.drawn(picture, width: width, height: height, over: background, as: form, from: cache)
        }

        func keep(_ picture: Picture) async throws(Picture.Renderer.Error) {
            var named: Set<Picture.Renderer.CPU.Cache.Key> = []
            Picture.Renderer.CPU.Cache.sources(of: picture, under: .dark, into: &named)
            var pending = named.filter { !cache.holds($0) }
            while !pending.isEmpty {
                let ready = cache.ready(among: pending)
                guard !ready.isEmpty else {
                    try Picture.Renderer.CPU.keep(picture, under: .dark, in: &cache)
                    return
                }
                for (key, drawn) in await Self.drawn(Array(ready), from: cache) {
                    switch drawn {
                    case .success(let raster): cache.keep(raster, for: key)
                    case .failure(let error): throw error
                    }
                }
                pending.subtract(ready)
            }
        }

        @concurrent
        static func drawn(
            _ keys: [Picture.Renderer.CPU.Cache.Key],
            from kept: Picture.Renderer.CPU.Cache
        ) async -> [(Picture.Renderer.CPU.Cache.Key, Result<Raster<Picture.Pixel>, Picture.Renderer.Error>)] {
            await withTaskGroup(of: (Picture.Renderer.CPU.Cache.Key, Result<Raster<Picture.Pixel>, Picture.Renderer.Error>).self) { group in
                for key in keys {
                    group.addTask {
                        do throws(Picture.Renderer.Error) {
                            return (key, .success(try key.source.raster(through: Picture.Renderer.cpu(kept, studio: key.studio))))
                        } catch {
                            return (key, .failure(error))
                        }
                    }
                }
                var drawn: [(Picture.Renderer.CPU.Cache.Key, Result<Raster<Picture.Pixel>, Picture.Renderer.Error>)] = []
                drawn.reserveCapacity(keys.count)
                for await made in group { drawn.append(made) }
                return drawn
            }
        }

        @concurrent
        static func drawn(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel,
            as form: Picture.Drawing.Form,
            from kept: Picture.Renderer.CPU.Cache
        ) async throws(Picture.Renderer.Error) -> Picture.Drawing.Frame {
            var cache = kept
            var raster = try Raster<Picture.Pixel>(width: width, height: height, over: background)
            try Picture.Renderer.CPU.render(picture, into: &raster, kept: &cache)
            switch form {
            case .working: return Picture.Drawing.Frame(pixels: .working(raster))
            case .encoded: return Picture.Drawing.Frame(pixels: .encoded(raster.map { Pixel::Pixel.BGRA($0) }))
            }
        }
    }
#endif

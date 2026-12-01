#if CPU && Drawing
    import Picture
    import Picture_Drawing

    extension Picture.Renderer.CPU {
        /// The one owner of the images the renderer in pure Swift keeps from one picture to the next: a picture's
        /// missing images are drawn and kept in a turn of its own, and the picture is drawn outside it, from a
        /// copy of what is kept.
        actor Owner {
            var cache: Cache
            /// The turns handed out to pictures, and the one whose missing images are drawn next: one picture at
            /// a time, in the order they asked, so what one draws and keeps, the next finds kept.
            var turns: (next: UInt64, serving: UInt64) = (0, 0)
            /// The pictures waiting for their turn.
            var waiting: [UInt64: CheckedContinuation<Void, Never>] = [:]

            init(bound: Int) {
                self.cache = Cache(bound: bound)
            }
        }
    }

    extension Picture.Renderer.CPU.Owner {
        /// A picture drawn over a background of `width` by `height` pixels, as the frame the drawing contract
        /// gives.
        func frame(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel,
            as form: Picture.Drawing.Form
        ) async throws(Picture.Renderer.Error) -> Picture.Drawing.Frame {
            let turn = turns.next
            turns.next += 1
            if turns.serving != turn {
                await withCheckedContinuation { waiting[turn] = $0 }
            }
            let kept: Result<Void, Picture.Renderer.Error>
            do throws(Picture.Renderer.Error) {
                kept = .success(try await keep(picture))
            } catch {
                kept = .failure(error)
            }
            turns.serving = turn + 1
            waiting.removeValue(forKey: turns.serving)?.resume()
            try kept.get()
            return try await Self.drawn(picture, width: width, height: height, over: background, as: form, from: cache)
        }

        /// Draws and keeps every kept image a picture names that is not kept yet, as deep as the sources' own
        /// pictures go: in rounds, each drawing off the owner and side by side the sources whose own pictures
        /// name nothing still missing, each from a copy of what is kept, so a source named at any depth is drawn
        /// once and after everything it names.
        func keep(_ picture: Picture) async throws(Picture.Renderer.Error) {
            var named: Set<Picture.Renderer.CPU.Cache.Key> = []
            Picture.Renderer.CPU.Cache.sources(of: picture, under: .dark, into: &named)
            var pending = named.filter { !cache.holds($0) }
            while !pending.isEmpty {
                let ready = pending.filter { key in
                    key.source.pictures.allSatisfy { cache.missing($0, under: key.studio).isEmpty }
                }
                guard !ready.isEmpty else {
                    try Picture.Renderer.CPU.keep(picture, under: .dark, in: &cache)
                    return
                }
                for (key, drawn) in await Self.drawn(Array(ready), from: cache) {
                    cache.keep(try drawn.get(), for: key)
                }
                pending.subtract(ready)
            }
        }

        /// Sources drawn off the owner, side by side, each through a renderer over a copy of what is kept.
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
                for await made in group { drawn.append(made) }
                return drawn
            }
        }

        /// A picture drawn off the owner, from the images it kept.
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
            var raster = Raster<Picture.Pixel>(width: width, height: height, repeating: background)
            try Picture.Renderer.CPU.render(picture, into: &raster, kept: &cache)
            switch form {
            case .working: return Picture.Drawing.Frame(pixels: .working(raster))
            case .encoded: return Picture.Drawing.Frame(pixels: .encoded(raster.map { Pixel::Pixel.BGRA($0) }))
            }
        }
    }
#endif

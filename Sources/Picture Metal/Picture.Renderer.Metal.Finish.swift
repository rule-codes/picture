#if Metal && canImport(Metal)
    import Dispatch
    import Picture
    import Synchronization

    extension Picture.Renderer.Metal {
        /// The end of one set of commands, told once, with why they failed if they did. Commands that read what
        /// others make are sent only once those have ended: the GPU gives up, with a timeout, on commands that
        /// wait for an event more than a few seconds, however well the commands they wait for are doing.
        final class Finish: Sendable {
            private let group = DispatchGroup()
            private let told = Mutex<(ended: Bool, failure: Picture.Renderer.Error.Device?)>((ended: false, failure: nil))

            init() {
                group.enter()
            }
        }
    }

    extension Picture.Renderer.Metal.Finish {
        /// Why the commands failed: nil while they have not ended, and once they have completed.
        var failure: Picture.Renderer.Error.Device? { told.withLock { $0.failure } }

        /// Tells the end, and gives whether it was told now: the first telling holds. Commands never sent are told
        /// to have failed, and Metal calls their completion once more when they are let go.
        @discardableResult
        func end(_ failure: Picture.Renderer.Error.Device?) -> Bool {
            let first = told.withLock { told in
                guard !told.ended else { return false }
                told = (ended: true, failure: failure)
                return true
            }
            if first { group.leave() }
            return first
        }

        /// Waits for the end on the calling thread, and gives why the commands failed if they did.
        func wait() -> Picture.Renderer.Error.Device? {
            group.wait()
            return failure
        }

        /// Calls `body` once every one of some ends is told, with the first failure among them: at once, on the
        /// calling thread, where there are none.
        static func all(
            _ ends: [Picture.Renderer.Metal.Finish],
            then body: @escaping @Sendable (Picture.Renderer.Error.Device?) -> Void
        ) {
            guard !ends.isEmpty else { return body(nil) }
            let every = DispatchGroup()
            for end in ends {
                every.enter()
                end.group.notify(queue: .global(qos: .userInitiated)) { every.leave() }
            }
            every.notify(queue: .global(qos: .userInitiated)) {
                body(ends.lazy.compactMap(\.failure).first)
            }
        }
    }
#endif

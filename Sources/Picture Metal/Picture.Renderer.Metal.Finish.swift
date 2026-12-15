#if Metal && canImport(Metal)
    import Dispatch
    import Picture
    import Synchronization

    extension Picture.Renderer.Metal {
        final class Finish: Sendable {
            private let group = DispatchGroup()
            // swift-linter:disable:next lock without reason
            // REASON: told from Metal's completion handler on its own thread and read after a blocking wait on the group; no await inside.
            private let told = Mutex<(ended: Bool, failure: Picture.Renderer.Error.Device?)>((ended: false, failure: nil))

            init() {
                group.enter()
            }
        }
    }

    extension Picture.Renderer.Metal.Finish {
        var failure: Picture.Renderer.Error.Device? { told.withLock { $0.failure } }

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

        func wait() -> Picture.Renderer.Error.Device? {
            group.wait()
            return failure
        }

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

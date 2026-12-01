import Testing

#if Metal && canImport(Metal)
    import Lock
    import Picture
    @testable import Picture_Metal

    extension `Metal Tests` {
        static let failure = Picture.Renderer.Error.Device("commit()", reason: "a timeout")

        @Test
        func `Commands that read what others draw are sent only once every one of those has ended, and with the failure one ended with`() async {
            let first = Picture.Renderer.Metal.Finish()
            let second = Picture.Renderer.Metal.Finish()
            let sent = Lock(0)
            let (told, sink) = AsyncStream<Picture.Renderer.Error.Device?>.makeStream()
            Picture.Renderer.Metal.Finish.all([first, second]) { failure in
                sent.withLock { $0 += 1 }
                sink.yield(failure)
            }
            first.end(Self.failure)
            #expect(sent.withLock { $0 } == 0)
            second.end(nil)
            var answers = told.makeAsyncIterator()
            let answer = await answers.next()
            #expect(answer == .some(Self.failure))
            #expect(sent.withLock { $0 } == 1)
            #expect(first.wait() == Self.failure)
            #expect(second.wait() == nil)
        }

        @Test
        func `An end is told once: the first telling holds, and a second is nothing`() {
            let finish = Picture.Renderer.Metal.Finish()
            #expect(finish.end(Self.failure))
            #expect(!finish.end(nil))
            #expect(finish.wait() == Self.failure)
        }

        @Test
        func `A device's failure says which call failed and what the device said`() {
            #expect("\(Self.failure)" == "commit(): a timeout")
            #expect("\(Picture.Renderer.Error.Device("makeBuffer(length: 16)"))" == "makeBuffer(length: 16) gave nothing")
        }
    }
#endif

import Standard_Library_Extensions_Test_Support
import Testing

#if Metal && canImport(Metal)
    import Picture
    @testable import Picture_Metal
    import Synchronization

    extension `Metal Tests` {
        final class Sent: Sendable {
            let count = Atomic<Int>(0)
        }

        static let failure = Picture.Renderer.Error.Device("commit()", reason: "a timeout")

        @Test(.hang)
        func `Commands that read what others draw are sent only once every one of those has ended, and with the failure one ended with`() async {
            let first = Picture.Renderer.Metal.Finish()
            let second = Picture.Renderer.Metal.Finish()
            let sent = Sent()
            let (told, sink) = AsyncStream<Picture.Renderer.Error.Device?>.makeStream()
            Picture.Renderer.Metal.Finish.all([first, second]) { failure in
                sent.count.add(1, ordering: .sequentiallyConsistent)
                sink.yield(failure)
            }
            first.end(Self.failure)
            #expect(sent.count.load(ordering: .sequentiallyConsistent) == 0)
            second.end(nil)
            var answers = told.makeAsyncIterator()
            let answer = await answers.next()
            #expect(answer == .some(Self.failure))
            #expect(sent.count.load(ordering: .sequentiallyConsistent) == 1)
            #expect(first.wait() == Self.failure)
            #expect(second.wait() == nil)
        }

        @Test(.hang)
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

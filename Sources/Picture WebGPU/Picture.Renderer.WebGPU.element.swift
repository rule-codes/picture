#if WebGPU
    import Picture

    extension Picture.Renderer.WebGPU {
        static func element<Element>(_ index: Int, of all: [Element]) throws(Picture.Renderer.Error) -> Element {
            guard index >= 0, index < all.count else { throw .unsupported }
            return all[index]
        }

        static func product(_ one: Int, _ other: Int) throws(Picture.Renderer.Error) -> Int {
            let (product, overflow) = one.multipliedReportingOverflow(by: other)
            guard !overflow else { throw .unsupported }
            return product
        }
    }
#endif

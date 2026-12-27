#if CPU
    package import Picture

    extension Picture.Renderer.CPU {
        package struct Box: Hashable, Sendable {
            package let corners: SIMD4<Int32>

            package init(left: Int, top: Int, right: Int, bottom: Int) {
                self.corners = SIMD4(Self.held(left), Self.held(top), Self.held(right), Self.held(bottom))
            }
        }
    }

    extension Picture.Renderer.CPU.Box {
        package static var empty: Self { Self(left: 0, top: 0, right: 0, bottom: 0) }

        package static let reach: Int32 = 0x3FFF_FF00

        static let least: Int32 = -0x3FFF_FF00

        static func held(_ edge: Int) -> Int32 { Swift.min(Swift.max(Int32(clamping: edge), least), reach) }

        static func held(_ edge: Double) -> Int { Int(Int32(exactly: edge) ?? (edge < 0 ? least : reach)) }

        package static func pixels(_ length: Double) -> Int {
            length > 0 ? held(length.rounded(.up)) : 0
        }

        package var left: Int { Int(corners.x) }

        package var top: Int { Int(corners.y) }

        package var right: Int { Int(corners.z) }

        package var bottom: Int { Int(corners.w) }

        package var width: Int { Swift.max(right - left, 0) }

        package var height: Int { Swift.max(bottom - top, 0) }

        package var area: Int { Int(clamping: Int64(width) &* Int64(height)) }

        package init(x low: Double, _ high: Double, y top: Double, _ bottom: Double) {
            guard !low.isNaN, !high.isNaN, !top.isNaN, !bottom.isNaN, low <= high, top <= bottom else {
                self = .empty
                return
            }
            self.init(
                left: Self.held(low.rounded(.down)),
                top: Self.held(top.rounded(.down)),
                right: Self.held(high.rounded(.up)),
                bottom: Self.held(bottom.rounded(.up))
            )
        }

        package init(_ rectangle: Picture.Plane.Rectangle, _ transform: Picture.Transform) {
            let x = (rectangle.llx.underlying, rectangle.urx.underlying)
            let y = (rectangle.lly.underlying, rectangle.ury.underlying)
            let corners = [
                transform.applied(to: Vector([x.0, y.0])),
                transform.applied(to: Vector([x.1, y.0])),
                transform.applied(to: Vector([x.0, y.1])),
                transform.applied(to: Vector([x.1, y.1])),
            ]
            let across = corners.map { $0[0] }
            let down = corners.map { $0[1] }
            self.init(around: across, down)
        }

        init(around across: [Double], _ down: [Double]) {
            guard across.allSatisfy({ !$0.isNaN }), down.allSatisfy({ !$0.isNaN }) else {
                self = .empty
                return
            }
            self.init(
                x: across.reduce(.infinity, Swift.min),
                across.reduce(-.infinity, Swift.max),
                y: down.reduce(.infinity, Swift.min),
                down.reduce(-.infinity, Swift.max)
            )
        }

        package func intersection(_ other: Self) -> Self {
            let result = Self(
                left: Swift.max(left, other.left),
                top: Swift.max(top, other.top),
                right: Swift.min(right, other.right),
                bottom: Swift.min(bottom, other.bottom)
            )
            return result.area > 0 ? result : .empty
        }

        package func union(_ other: Self) -> Self {
            guard area > 0 else { return other }
            guard other.area > 0 else { return self }
            return Self(
                left: Swift.min(left, other.left),
                top: Swift.min(top, other.top),
                right: Swift.max(right, other.right),
                bottom: Swift.max(bottom, other.bottom)
            )
        }

        package func expanded(_ across: Int, _ down: Int) -> Self {
            guard area > 0 else { return self }
            let across = Int(Self.held(across))
            let down = Int(Self.held(down))
            return Self(left: left - across, top: top - down, right: right + across, bottom: bottom + down)
        }

        package func moved(_ across: Int, _ down: Int) -> Self {
            let across = Int(Self.held(across))
            let down = Int(Self.held(down))
            return Self(left: left + across, top: top + down, right: right + across, bottom: bottom + down)
        }

        package func index(_ x: Int, _ y: Int) -> Int {
            (y &- top) &* width &+ (x &- left)
        }

        package func contains(_ x: Int, _ y: Int) -> Bool {
            x >= left && x < right && y >= top && y < bottom
        }

        package var region: Raster<Float>.Region {
            Raster<Float>.Region(x: .zero, y: .zero, width: Cardinal(width.magnitude), height: Cardinal(height.magnitude))
        }
    }
#endif

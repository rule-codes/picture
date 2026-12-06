#if CPU
    package import Picture

    extension Picture.Renderer.CPU {
        /// A rectangle of whole pixels of raster space: columns `left` up to `right`, rows `top` up to `bottom`.
        /// It may reach left of or above the raster, as a sheet with margins does.
        package struct Box: Hashable, Sendable {
            package var left: Int
            package var top: Int
            package var right: Int
            package var bottom: Int

            package init(left: Int, top: Int, right: Int, bottom: Int) {
                self.left = left
                self.top = top
                self.right = right
                self.bottom = bottom
            }
        }
    }

    extension Picture.Renderer.CPU.Box {
        /// The box with no pixels.
        package static var empty: Self { Self(left: 0, top: 0, right: 0, bottom: 0) }

        /// How far any coordinate of a box may lie from the origin.
        package static let reach: Double = 1_073_741_824

        package var width: Int { Swift.max(right - left, 0) }

        package var height: Int { Swift.max(bottom - top, 0) }

        /// The number of pixels in the box.
        package var area: Int { width * height }

        /// The smallest box whose pixels hold every point from (`low`, `high`) along x and y, or none for a bound
        /// that is not a number.
        package init(x low: Double, _ high: Double, y top: Double, _ bottom: Double) {
            guard !low.isNaN, !high.isNaN, !top.isNaN, !bottom.isNaN, low <= high, top <= bottom else {
                self = .empty
                return
            }
            let reach = Self.reach
            self.init(
                left: Int(Swift.min(Swift.max(low.rounded(.down), -reach), reach)),
                top: Int(Swift.min(Swift.max(top.rounded(.down), -reach), reach)),
                right: Int(Swift.min(Swift.max(high.rounded(.up), -reach), reach)),
                bottom: Int(Swift.min(Swift.max(bottom.rounded(.up), -reach), reach))
            )
        }

        /// The box around a rectangle of some space, after a transform into raster space.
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
            guard across.allSatisfy({ !$0.isNaN }), down.allSatisfy({ !$0.isNaN }) else {
                self = .empty
                return
            }
            self.init(
                x: across.min() ?? 0,
                across.max() ?? 0,
                y: down.min() ?? 0,
                down.max() ?? 0
            )
        }

        /// The pixels in both boxes.
        package func intersection(_ other: Self) -> Self {
            let result = Self(
                left: Swift.max(left, other.left),
                top: Swift.max(top, other.top),
                right: Swift.min(right, other.right),
                bottom: Swift.min(bottom, other.bottom)
            )
            return result.area > 0 ? result : .empty
        }

        /// The smallest box holding the pixels of both.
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

        /// The box grown by a number of pixels on the left and right, and another above and below.
        package func expanded(_ across: Int, _ down: Int) -> Self {
            guard area > 0 else { return self }
            return Self(left: left - across, top: top - down, right: right + across, bottom: bottom + down)
        }

        /// The box moved by a number of pixels across and down.
        package func moved(_ across: Int, _ down: Int) -> Self {
            Self(left: left + across, top: top + down, right: right + across, bottom: bottom + down)
        }

        /// The pixel's position in a row-by-row list of the box's pixels.
        package func index(_ x: Int, _ y: Int) -> Int {
            (y - top) * width + (x - left)
        }

        /// Whether the pixel lies in the box.
        package func contains(_ x: Int, _ y: Int) -> Bool {
            x >= left && x < right && y >= top && y < bottom
        }

        /// The box as a region of a raster whose first pixel is the box's own.
        package var region: Raster<Float>.Region {
            Raster<Float>.Region(x: .zero, y: .zero, width: Cardinal(UInt(width)), height: Cardinal(UInt(height)))
        }
    }

    extension Picture.Renderer.CPU.Box {
        /// The box as a GPU renderer's kernels read it: left, top, right, bottom.
        package var corners: SIMD4<Int32> {
            SIMD4(Int32(clamping: left), Int32(clamping: top), Int32(clamping: right), Int32(clamping: bottom))
        }
    }
#endif

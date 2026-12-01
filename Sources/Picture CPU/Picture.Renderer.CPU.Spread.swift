#if CPU
    package import Picture

    extension Picture.Renderer.CPU {
        /// How a blur spreads a sheet along one axis: the Gaussian kernel itself below a deviation of
        /// `Spread.threshold` pixels, and from there on a cascade of boxes whose cost does not grow with the deviation.
        package enum Spread {
            case exact(Raster<Picture.Pixel>.Kernel<Float>)
            case boxes(Raster<SIMD4<Float>>.Cascade<Float>)
        }
    }

    extension Picture.Renderer.CPU.Spread {
        /// The deviation in pixels from which a blur is a cascade of boxes.
        static let threshold: Double = 2

        /// The passes of the cascade.
        static let passes: Cardinal = 5

        /// The spread of a Gaussian of a deviation in pixels, or nil for a deviation that is negative or not finite.
        package init?(deviation: Double) {
            do throws(Raster<Picture.Pixel>.Kernel<Float>.Error) {
                if deviation < Self.threshold {
                    self = .exact(try .gaussian(deviation: Float(deviation)))
                    return
                }
            } catch {
                return nil
            }
            do throws(Raster<SIMD4<Float>>.Kernel<Float>.Error) {
                self = .boxes(try .gaussian(deviation: Float(deviation), count: Self.passes))
            } catch {
                return nil
            }
        }

        /// How far the spread reads beyond a pixel on each side.
        package var reach: Int {
            switch self {
            case .exact(let kernel): Int(clamping: kernel.radius)
            case .boxes(let cascade): Int(clamping: cascade.reach)
            }
        }

        /// The pixels as four lanes, red, green, blue and alpha.
        static func lanes(_ pixel: Picture.Pixel) -> SIMD4<Float> {
            SIMD4(pixel.color.red, pixel.color.green, pixel.color.blue, pixel.alpha)
        }

        /// Four lanes as a pixel.
        static func pixel(_ lanes: SIMD4<Float>) -> Picture.Pixel {
            Picture.Pixel(color: .init(red: lanes[0], green: lanes[1], blue: lanes[2]), alpha: lanes[3])
        }

        /// A raster spread across by one spread and down by another, transparent beyond its edge.
        static func applied(
            _ across: Self,
            _ down: Self,
            to raster: Raster<Picture.Pixel>
        ) -> Raster<Picture.Pixel> {
            down.spread(across.spread(raster, down: false), down: true)
        }

        /// A raster spread along one axis.
        func spread(_ raster: Raster<Picture.Pixel>, down: Bool) -> Raster<Picture.Pixel> {
            switch self {
            case .exact(let kernel):
                return raster.convolved(
                    horizontal: down ? .identity : kernel,
                    vertical: down ? kernel : .identity,
                    edge: .constant(.transparent)
                ) { from, to, parameter in
                    from.interpolated(to: to, at: parameter)
                }

            case .boxes(let cascade):
                return raster.map(Self.lanes)
                    .smoothed(horizontal: down ? .identity : cascade, vertical: down ? cascade : .identity, edge: .constant(.zero))
                    .map(Self.pixel)
            }
        }
    }
#endif

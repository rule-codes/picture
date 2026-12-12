public import Angle
public import Matrix
import Numeric
public import Point
public import Projection
import Standard_Library_Extensions
public import Vector

extension Picture.Scene {
    public struct Camera: Sendable, Hashable {
        public var projection: Projection<Double>
        public var view: Matrix<4, 4, Double>

        public init(projection: Projection<Double>, view: Matrix<4, 4, Double> = .identity) {
            self.projection = projection
            self.view = view
        }
    }
}

extension Picture.Scene.Camera {
    public func clip(_ point: Point::Point<3, Double>, in model: Matrix<4, 4, Double> = .identity) -> Vector<4, Double> {
        Self.clip(point, through: map(of: model))
    }

    public func normalized(_ point: Point::Point<3, Double>, in model: Matrix<4, 4, Double> = .identity) -> Point::Point<3, Double>? {
        Self.normalized(point, through: map(of: model))
    }

    public func map(of model: Matrix<4, 4, Double>) -> Matrix<4, 4, Double> {
        Matrix(projection).multiplied(by: view).multiplied(by: model)
    }

    @inlinable
    public static func clip(_ point: Point::Point<3, Double>, through map: Matrix<4, 4, Double>) -> Vector<4, Double> {
        map.applied(to: Vector([point[0], point[1], point[2], 1]))
    }

    @inlinable
    public static func normalized(_ point: Point::Point<3, Double>, through map: Matrix<4, 4, Double>) -> Point::Point<3, Double>? {
        let clip = clip(point, through: map)
        guard clip[3] > 0 else { return nil }
        return Point::Point([clip[0] / clip[3], clip[1] / clip[3], clip[2] / clip[3]])
    }

    public func direction(_ vector: Vector<3, Double>, in model: Matrix<4, 4, Double> = .identity) -> Vector<3, Double> {
        Self.direction(vector, through: eye(of: model))
    }

    public func eye(of model: Matrix<4, 4, Double>) -> Matrix<4, 4, Double> {
        view.multiplied(by: model)
    }

    @inlinable
    public static func direction(_ vector: Vector<3, Double>, through eye: Matrix<4, 4, Double>) -> Vector<3, Double> {
        func row(_ row: Int) -> Double {
            0 + eye[Ordinal(UInt(row)), 0] * vector[0] + eye[Ordinal(UInt(row)), 1] * vector[1] + eye[Ordinal(UInt(row)), 2] * vector[2] + eye[Ordinal(UInt(row)), 3] * 0
        }
        let moved = (row(0), row(1), row(2))
        let length = (moved.0 * moved.0 + moved.1 * moved.1 + moved.2 * moved.2).squareRoot()
        guard length > 0, length.isFinite else { return .zero }
        return Vector([moved.0 / length, moved.1 / length, moved.2 / length])
    }
}

extension Picture.Scene.Camera {
    public init(
        fieldOfView: Angle.Radian.Value<Double>,
        aspect: Double,
        near: Double,
        far: Double,
        depth: Projection<Double>.Depth,
        view: Matrix<4, 4, Double> = .identity
    ) throws(Projection<Double>.Error) {
        let projection = try Projection<Double>.perspective(fieldOfView: fieldOfView, aspect: aspect, near: near, far: far, depth: depth)
        self.init(projection: projection, view: view)
    }

    public init(
        fieldOfView: Angle.Radian.Value<Double>,
        aspect: Double,
        near: Double,
        far: Double,
        depth: Projection<Double>.Depth,
        pose: Pose
    ) throws(Projection<Double>.Error) {
        let projection = try Projection<Double>.perspective(fieldOfView: fieldOfView, aspect: aspect, near: near, far: far, depth: depth)
        self.init(projection: projection, pose: pose)
    }

    public init(
        focal: Double,
        viewport: Picture.Plane.Rectangle,
        near: Double,
        far: Double,
        depth: Projection<Double>.Depth,
        view: Matrix<4, 4, Double> = .identity
    ) throws(Projection<Double>.Error) {
        let width = viewport.urx.underlying - viewport.llx.underlying
        let height = viewport.ury.underlying - viewport.lly.underlying
        try self.init(
            fieldOfView: Projection<Double>.field(focal: focal, height: height),
            aspect: width / height,
            near: near,
            far: far,
            depth: depth,
            view: view
        )
    }

    public init(
        focal: Double,
        viewport: Picture.Plane.Rectangle,
        near: Double,
        far: Double,
        depth: Projection<Double>.Depth,
        pose: Pose
    ) throws(Projection<Double>.Error) {
        let lens = try Self(focal: focal, viewport: viewport, near: near, far: far, depth: depth)
        self.init(projection: lens.projection, pose: pose)
    }

    public init(projection: Projection<Double>, pose: Pose) {
        self.init(projection: projection, view: pose.view)
    }

    public init(
        projection: Projection<Double>,
        at place: Point::Point<3, Double>,
        yaw: Angle.Radian.Value<Double> = .zero,
        pitch: Angle.Radian.Value<Double> = .zero,
        roll: Angle.Radian.Value<Double> = .zero
    ) {
        self.init(projection: projection, pose: Pose(at: place, yaw: yaw, pitch: pitch, roll: roll))
    }

    public var pose: Pose? { Pose(view) }
}

extension Picture.Scene.Camera {
    public init(
        distance: Double,
        scale: Double,
        viewport: Picture.Plane.Rectangle,
        near: Double,
        far: Double,
        depth: Projection<Double>.Depth
    ) throws(Projection<Double>.Error) {
        let lens = try Self(focal: scale * distance, viewport: viewport, near: near, far: far, depth: depth)
        self.init(projection: lens.projection, view: .translation(Vector([0, 0, -distance])))
    }

    public init(
        distance: Double,
        fieldOfView: Angle.Radian.Value<Double>,
        viewport: Picture.Plane.Rectangle,
        near: Double,
        far: Double,
        depth: Projection<Double>.Depth
    ) throws(Projection<Double>.Error) {
        let width = viewport.urx.underlying - viewport.llx.underlying
        let height = viewport.ury.underlying - viewport.lly.underlying
        try self.init(
            fieldOfView: fieldOfView,
            aspect: width / height,
            near: near,
            far: far,
            depth: depth,
            view: .translation(Vector([0, 0, -distance]))
        )
    }

    public init(
        projection: Projection<Double>,
        around target: Point::Point<3, Double>,
        distance: Double,
        yaw: Angle.Radian.Value<Double> = .zero,
        pitch: Angle.Radian.Value<Double> = .zero,
        roll: Angle.Radian.Value<Double> = .zero
    ) {
        self.init(projection: projection, pose: Pose(around: target, distance: distance, yaw: yaw, pitch: pitch, roll: roll))
    }

    public init(
        projection: Projection<Double>,
        at place: Point::Point<3, Double>,
        looking target: Point::Point<3, Double>,
        up: Vector<3, Double> = Vector([0, 1, 0])
    ) throws(Matrix<4, 4, Double>.Error) {
        let view = try Matrix<4, 4, Double>.looking(
            at: Vector([target[0], target[1], target[2]]),
            from: Vector([place[0], place[1], place[2]]),
            up: up
        )
        self.init(projection: projection, view: view)
    }
}

extension Picture.Scene.Camera {
    public func point(under point: Picture.Plane.Point<2>, distance: Double, viewport: Picture.Plane.Rectangle) -> Point::Point<3, Double>? {
        guard let viewport = Picture.Scene.viewport(of: viewport), let pose = Matrix<4, 4, Double>.Rigid(view, within: 1e-6) else { return nil }
        let normalized = viewport.normalized(Point::Point<2, Double>(x: point[0], y: point[1]))
        let eye = projection.eye(normalized, distance: distance)
        let world = pose.inverse.applied(to: Vector([eye.x, eye.y, eye.z]))
        guard world[0].isFinite, world[1].isFinite, world[2].isFinite else { return nil }
        return Point::Point<3, Double>([world[0], world[1], world[2]])
    }

    public func placement(at point: Picture.Plane.Point<2>, distance: Double, viewport: Picture.Plane.Rectangle) -> Matrix<4, 4, Double>? {
        self.point(under: point, distance: distance, viewport: viewport).map { .translation(Vector([$0[0], $0[1], $0[2]])) }
    }
}

extension Picture.Scene.Camera {
    public func distance(of point: Point::Point<3, Double>, in model: Matrix<4, 4, Double> = .identity) -> Double {
        Self.distance(of: point, through: eye(of: model))
    }

    @inlinable
    public static func distance(of point: Point::Point<3, Double>, through eye: Matrix<4, 4, Double>) -> Double {
        -(eye[2, 0] * point[0] + eye[2, 1] * point[1] + eye[2, 2] * point[2] + eye[2, 3])
    }

    @inlinable
    public func distance(at depth: Double) -> Double? {
        guard let eye = projection.eye(Point::Point<3, Double>([0, 0, depth])) else { return nil }
        return -eye[2]
    }

    public func sight(
        of point: Point::Point<3, Double>,
        in model: Matrix<4, 4, Double> = .identity,
        viewport: Picture.Plane.Rectangle,
        focus: Focus? = nil
    ) -> Sight? {
        guard let normalized = normalized(point, in: model) else { return nil }
        let ahead = distance(of: point, in: model)
        return Sight(
            position: Picture.Scene.Position(normalized, in: viewport),
            distance: ahead,
            ahead: normalized[2] >= projection.depth.range.lowerBound,
            blur: focus?.blur(at: ahead) ?? 0
        )
    }

    public func place(
        of point: Point::Point<3, Double>,
        in model: Matrix<4, 4, Double> = .identity,
        viewport: Picture.Plane.Rectangle,
        beyond nearest: Double = 0
    ) -> Picture.Plane.Point<2>? {
        guard let sight = sight(of: point, in: model, viewport: viewport), sight.ahead, sight.distance > nearest else { return nil }
        return sight.position.point
    }
}

extension Picture.Scene.Camera {
    public func interpolated(to other: Self, at share: Double) -> Self {
        if share == 0 || self == other { return self }
        if share == 1 { return other }
        return Self(projection: Self.interpolated(projection, other.projection, at: share), view: Self.interpolated(view, other.view, at: share))
    }

    static func interpolated(_ first: Projection<Double>, _ second: Projection<Double>, at share: Double) -> Projection<Double> {
        first.interpolated(to: second, at: share)
    }

    static func interpolated(_ first: Matrix<4, 4, Double>, _ second: Matrix<4, 4, Double>, at share: Double) -> Matrix<4, 4, Double> {
        guard let start = Matrix<4, 4, Double>.Rigid(first, within: 1e-6), let end = Matrix<4, 4, Double>.Rigid(second, within: 1e-6) else {
            return Matrix<4, 4, Double>(
                rows: InlineArray { row in
                    InlineArray { column in first.rows[row][column].interpolated(to: second.rows[row][column], at: share) }
                }
            )
        }
        return start.inverse.interpolated(to: end.inverse, at: share).inverse.matrix
    }
}

extension Picture.Scene.Camera {
    public func radius(
        of radius: Double,
        at center: Point::Point<3, Double>,
        in model: Matrix<4, 4, Double> = .identity,
        viewport: Picture.Plane.Rectangle
    ) -> Double? {
        guard let viewport = Picture.Scene.viewport(of: viewport) else { return nil }
        let eye = eye(of: model).applied(to: Vector([center[0], center[1], center[2], 1]))
        return projection.radius(of: radius, at: Point::Point<3, Double>(x: eye[0], y: eye[1], z: eye[2]), in: viewport).map(abs)
    }
}

extension Picture.Scene.Camera {
    public static func perspective(
        fieldOfView: Angle.Radian.Value<Double>,
        aspect: Double,
        near: Double,
        far: Double,
        depth: Projection<Double>.Depth,
        view: Matrix<4, 4, Double> = .identity
    ) -> Self {
        do throws(Projection<Double>.Error) {
            return try Self(fieldOfView: fieldOfView, aspect: aspect, near: near, far: far, depth: depth, view: view)
        } catch {
            preconditionFailure("A perspective's field of view, aspect, near and far make a view volume: \(error)")
        }
    }

    public static func perspective(
        focal: Double,
        viewport: Picture.Plane.Rectangle,
        near: Double,
        far: Double,
        depth: Projection<Double>.Depth,
        view: Matrix<4, 4, Double> = .identity
    ) -> Self {
        do throws(Projection<Double>.Error) {
            return try Self(focal: focal, viewport: viewport, near: near, far: far, depth: depth, view: view)
        } catch {
            preconditionFailure("A focal length, a viewport with height, near and far make a view volume: \(error)")
        }
    }

    public static func perspective(
        distance: Double,
        scale: Double,
        viewport: Picture.Plane.Rectangle,
        near: Double,
        far: Double,
        depth: Projection<Double>.Depth
    ) -> Self {
        do throws(Projection<Double>.Error) {
            return try Self(distance: distance, scale: scale, viewport: viewport, near: near, far: far, depth: depth)
        } catch {
            preconditionFailure("A distance, a scale, a viewport with height, near and far make a view volume: \(error)")
        }
    }

    public static func perspective(
        distance: Double,
        fieldOfView: Angle.Radian.Value<Double>,
        viewport: Picture.Plane.Rectangle,
        near: Double,
        far: Double,
        depth: Projection<Double>.Depth
    ) -> Self {
        do throws(Projection<Double>.Error) {
            return try Self(distance: distance, fieldOfView: fieldOfView, viewport: viewport, near: near, far: far, depth: depth)
        } catch {
            preconditionFailure("A distance, a field of view, a viewport with height, near and far make a view volume: \(error)")
        }
    }

    public static func looking(
        at target: Point::Point<3, Double>,
        from place: Point::Point<3, Double>,
        up: Vector<3, Double> = Vector([0, 1, 0]),
        projection: Projection<Double>
    ) -> Self {
        do throws(Matrix<4, 4, Double>.Error) {
            return try Self(projection: projection, at: place, looking: target, up: up)
        } catch {
            preconditionFailure("A camera looks at a target away from its place, with up off the line of sight: \(error)")
        }
    }
}

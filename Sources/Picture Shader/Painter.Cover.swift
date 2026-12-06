extension Painter {
    /// The coverage of one row of an area by straight edges: each edge's signed area added to the pixels of the row it
    /// crosses, and the running sum along the row the winding, held to one under nonzero and folded under even-odd. A
    /// row reads only the edges that cross it, listed from its offset to the next row's, in the order of the edges.
    ///
    /// The lanes of one row clear its sums side by side, the first adds the edges in order, and the lanes sum the row
    /// a block of columns at a time, each block carrying on from the one before.
    package struct Cover: Shader.Kernel {
        let edges: Shader.Buffer<SIMD4<Float>>
        /// The area's columns and rows, and whether the rule is even-odd.
        let shape: SIMD4<Int32>
        let sums: Shader.Buffer<Float>
        let coverage: Shader.Buffer<Float>
        let offsets: Shader.Buffer<Int32>
        let indices: Shader.Buffer<Int32>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            edges = arguments[0]
            shape = arguments[1][0]
            sums = arguments[2]
            coverage = arguments[3]
            offsets = arguments[4]
            indices = arguments[5]
        }
    }
}

extension Painter.Cover {
    @inline(always)
    package func run(at place: Shader.Place) {
        let width = shape.x
        let row = Int32(bitPattern: place.row)
        guard row < shape.y else { return }
        let span = width &+ 2
        let start = row &* span
        let lane = Shader.Lane.index
        let lanes = Shader.Lane.count
        // WHY: Only as many places of a row as there are lanes have work.
        #if !SHADER
            guard place.column == 0 else { return }
        #endif
        var x = lane
        while x < span {
            sums[start &+ x] = 0
            x &+= lanes
        }
        Shader.Lane.wait()
        if lane == 0 {
            var listed = offsets[row]
            let end = offsets[row &+ 1]
            while listed < end {
                add(edges[indices[listed]], row: Float(row), to: start)
                listed &+= 1
            }
        }
        Shader.Lane.wait()
        var carried: Float = 0
        var block: Int32 = 0
        while block < width {
            let x = block &+ lane
            let running = carried + Shader.Lane.sum(x < width ? sums[start &+ x] : 0)
            carried = Shader.Lane.last(running)
            if x < width {
                let winding = abs(running)
                coverage[row &* width &+ x] =
                    shape.w != 0 ? abs(winding - 2 * (winding / 2).rounded(.toNearestOrEven)) : Swift.min(winding, 1)
            }
            block &+= lanes
        }
    }

    /// Adds the part of an edge within a row.
    @inline(always)
    func add(_ edge: SIMD4<Float>, row top: Float, to start: Int32) {
        let bottom = top + 1
        let rising = edge.y > edge.w
        let from = rising ? SIMD2(edge.z, edge.w) : SIMD2(edge.x, edge.y)
        let to = rising ? SIMD2(edge.x, edge.y) : SIMD2(edge.z, edge.w)
        guard to.y > top, from.y < bottom, to.y > from.y else { return }
        let slope = (to.x - from.x) / (to.y - from.y)
        let first = Swift.max(top, from.y)
        let last = Swift.min(bottom, to.y)
        piece(
            from: SIMD2(from.x + (first - from.y) * slope, first),
            to: SIMD2(from.x + (last - from.y) * slope, last),
            direction: rising ? -1 : 1,
            start
        )
    }

    /// A piece of an edge within one row, cut at the row's sides: what lies left of the row adds its height to the
    /// first pixel, what lies right of it adds nothing the row shows.
    @inline(always)
    func piece(from: SIMD2<Float>, to: SIMD2<Float>, direction: Float, _ start: Int32) {
        let right = Float(shape.x)
        var (near, far) = from.x > to.x ? (to, from) : (from, to)
        if !(far.x > near.x) {
            let height = abs(far.y - near.y) * direction
            if near.x <= 0 { sums[start] += height } else if near.x < right { accumulate(near.x, near.x, height, start) }
            return
        }
        let slope = (far.y - near.y) / (far.x - near.x)
        if near.x < 0 {
            let cut = far.x <= 0 ? far.y : near.y + (0 - near.x) * slope
            sums[start] += abs(cut - near.y) * direction
            if far.x <= 0 { return }
            near = SIMD2(0, cut)
        }
        if near.x >= right { return }
        if far.x > right { far = SIMD2(right, near.y + (right - near.x) * slope) }
        accumulate(near.x, far.x, abs(far.y - near.y) * direction, start)
    }

    /// The signed area a piece of an edge within one row adds to the row's pixels, the piece running from one x to
    /// another across a height, negative going up, both within the row: the area left of the piece in each pixel it
    /// crosses, and the rest in the pixel after, so that a running sum along the row is the winding.
    @inline(always)
    func accumulate(_ x: Float, _ next: Float, _ height: Float, _ start: Int32) {
        Self.accumulate(sums, x, next, height, start)
    }

    @inline(never)
    static func accumulate(_ sums: Shader.Buffer<Float>, _ x: Float, _ next: Float, _ height: Float, _ start: Int32) {
        let from = Swift.min(x, next)
        let to = Swift.max(x, next)
        let floor = from.rounded(.down)
        let first = start &+ Int32(floor)
        let last = start &+ Int32(to.rounded(.up))
        if last <= first &+ 1 {
            let middle = 0.5 * (x + next) - floor
            sums[first] += height - height * middle
            sums[first &+ 1] += height * middle
            return
        }
        let s = 1 / (to - from)
        let before = from - floor
        let a0 = 0.5 * s * (1 - before) * (1 - before)
        let after = to - to.rounded(.up) + 1
        let am = 0.5 * s * after * after
        sums[first] += height * a0
        if last == first &+ 2 {
            sums[first &+ 1] += height * (1 - a0 - am)
        } else {
            let a1 = s * (1.5 - before)
            sums[first &+ 1] += height * (a1 - a0)
            var place = first &+ 2
            while place < last &- 1 {
                sums[place] += height * s
                place &+= 1
            }
            let a2 = a1 + Float(last &- first &- 3) * s
            sums[last &- 1] += height * (1 - a2 - am)
        }
        sums[last] += height * am
    }
}

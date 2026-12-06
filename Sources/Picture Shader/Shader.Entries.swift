#if SHADER

    @_expose(wasm, "kernel_grain")
    @_cdecl("kernel_grain")
    public func grain(column: UInt32, row: UInt32) {
        Painter.Grain(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_gradients")
    @_cdecl("kernel_gradients")
    public func gradients(column: UInt32, row: UInt32) {
        Painter.Lattice(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_displacement")
    @_cdecl("kernel_displacement")
    public func displacement(column: UInt32, row: UInt32) {
        Painter.Displacing(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_displaced")
    @_cdecl("kernel_displaced")
    public func displaced(column: UInt32, row: UInt32) {
        Painter.Displaced(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_composite")
    @_cdecl("kernel_composite")
    public func composite(column: UInt32, row: UInt32) {
        Painter.Composite(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_stamp")
    @_cdecl("kernel_stamp")
    public func stamp(column: UInt32, row: UInt32) {
        Painter.Stamp(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_placed")
    @_cdecl("kernel_placed")
    public func placed(column: UInt32, row: UInt32) {
        Painter.Placed(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_copy")
    @_cdecl("kernel_copy")
    public func copy(column: UInt32, row: UInt32) {
        Painter.Copy(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_flood")
    @_cdecl("kernel_flood")
    public func flood(column: UInt32, row: UInt32) {
        Painter.Flood(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_paint")
    @_cdecl("kernel_paint")
    public func paint(column: UInt32, row: UInt32) {
        Painter.Paint(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_pictured")
    @_cdecl("kernel_pictured")
    public func pictured(column: UInt32, row: UInt32) {
        Painter.Pictured(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_folding")
    @_cdecl("kernel_folding")
    public func folding(column: UInt32, row: UInt32) {
        Painter.Folding(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_resolve")
    @_cdecl("kernel_resolve")
    public func resolve(column: UInt32, row: UInt32) {
        Painter.Resolve(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_chain")
    @_cdecl("kernel_chain")
    public func chain(column: UInt32, row: UInt32) {
        Painter.Chain(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_threshold")
    @_cdecl("kernel_threshold")
    public func threshold(column: UInt32, row: UInt32) {
        Painter.Threshold(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_shrink")
    @_cdecl("kernel_shrink")
    public func shrink(column: UInt32, row: UInt32) {
        Painter.Shrink(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_grow")
    @_cdecl("kernel_grow")
    public func grow(column: UInt32, row: UInt32) {
        Painter.Grow(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_encode")
    @_cdecl("kernel_encode")
    public func encode(column: UInt32, row: UInt32) {
        Painter.Encode(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_present")
    @_cdecl("kernel_present")
    public func present(column: UInt32, row: UInt32) {
        Painter.Present(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_cover")
    @_cdecl("kernel_cover")
    public func cover(column: UInt32, row: UInt32) {
        Painter.Cover(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_warped")
    @_cdecl("kernel_warped")
    public func warped(column: UInt32, row: UInt32) {
        Painter.Warp(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_projected")
    @_cdecl("kernel_projected")
    public func projected(column: UInt32, row: UInt32) {
        Painter.Projected(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_staged")
    @_cdecl("kernel_staged")
    public func staged(column: UInt32, row: UInt32) {
        Painter.Staged(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_lit")
    @_cdecl("kernel_lit")
    public func lit(column: UInt32, row: UInt32) {
        Painter.Lit(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_silhouette")
    @_cdecl("kernel_silhouette")
    public func silhouette(column: UInt32, row: UInt32) {
        Painter.Silhouette(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_columns")
    @_cdecl("kernel_columns")
    public func columns(column: UInt32, row: UInt32) {
        Painter.Columns(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_rows")
    @_cdecl("kernel_rows")
    public func rows(column: UInt32, row: UInt32) {
        Painter.Rows(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_shadowed")
    @_cdecl("kernel_shadowed")
    public func shadowed(column: UInt32, row: UInt32) {
        Painter.Shadowed(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_frosted")
    @_cdecl("kernel_frosted")
    public func frosted(column: UInt32, row: UInt32) {
        Painter.Frosted(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_glazed")
    @_cdecl("kernel_glazed")
    public func glazed(column: UInt32, row: UInt32) {
        Painter.Glazed(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_paneShadowed")
    @_cdecl("kernel_paneShadowed")
    public func pane(shadowed column: UInt32, row: UInt32) {
        Painter.PaneShadowed(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_paneGlazed")
    @_cdecl("kernel_paneGlazed")
    public func pane(glazed column: UInt32, row: UInt32) {
        Painter.PaneGlazed(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_raise")
    @_cdecl("kernel_raise")
    public func raise(column: UInt32, row: UInt32) {
        Painter.Raise(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_lower")
    @_cdecl("kernel_lower")
    public func lower(column: UInt32, row: UInt32) {
        Painter.Lower(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "vertex_whole")
    @_cdecl("vertex_whole")
    public func whole(vertex: UInt32, instance: UInt32) {
        Shader.give(Painter.Whole(.init()).run(vertex: vertex, instance: instance))
    }

    @_expose(wasm, "fragment_shown")
    @_cdecl("fragment_shown")
    public func shown(x: Float, y: Float) {
        Shader.result(Painter.Shown(.init()).run(at: SIMD2(x, y), .taken))
    }

    @_expose(wasm, "fragment_presented")
    @_cdecl("fragment_presented")
    public func presented(x: Float, y: Float) {
        Shader.result(Painter.Presented(.init()).run(at: SIMD2(x, y), .taken))
    }

    @_expose(wasm, "vertex_sweep")
    @_cdecl("vertex_sweep")
    public func sweep(vertex: UInt32, instance: UInt32) {
        Shader.give(Painter.Sweep(.init()).run(vertex: vertex, instance: instance))
    }

    @_expose(wasm, "vertex_patch")
    @_cdecl("vertex_patch")
    public func patch(vertex: UInt32, instance: UInt32) {
        Shader.give(Painter.Patch(.init()).run(vertex: vertex, instance: instance))
    }

    @_expose(wasm, "fragment_swept")
    @_cdecl("fragment_swept")
    public func swept(x: Float, y: Float) {
        Shader.result(Painter.Swept(.init()).run(at: SIMD2(x, y), .taken))
    }

    @_expose(wasm, "fragment_patched")
    @_cdecl("fragment_patched")
    public func patched(x: Float, y: Float) {
        Shader.result(Painter.Patched(.init()).run(at: SIMD2(x, y), .taken))
    }

    @_expose(wasm, "kernel_brushed")
    @_cdecl("kernel_brushed")
    public func brushed(column: UInt32, row: UInt32) {
        Painter.Brushed(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "kernel_imaged")
    @_cdecl("kernel_imaged")
    public func imaged(column: UInt32, row: UInt32) {
        Painter.Imaged(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "fragment_layered")
    @_cdecl("fragment_layered")
    public func layered(x: Float, y: Float) {
        Shader.result(Painter.Layered(.init()).run(at: SIMD2(x, y), .taken))
    }

    @_expose(wasm, "fragment_brush")
    @_cdecl("fragment_brush")
    public func brush(x: Float, y: Float) {
        Shader.result(Painter.Brush(.init()).run(at: SIMD2(x, y), .taken))
    }

    @_expose(wasm, "fragment_print")
    @_cdecl("fragment_print")
    public func print(x: Float, y: Float) {
        Shader.result(Painter.Print(.init()).run(at: SIMD2(x, y), .taken))
    }

    @_expose(wasm, "fragment_spread")
    @_cdecl("fragment_spread")
    public func spread(x: Float, y: Float) {
        Shader.result(Painter.Spread(.init()).run(at: SIMD2(x, y), .taken))
    }

    @_expose(wasm, "fragment_grained")
    @_cdecl("fragment_grained")
    public func grained(x: Float, y: Float) {
        Shader.result(Painter.Grained(.init()).run(at: SIMD2(x, y), .taken))
    }

    @_expose(wasm, "fragment_shifted")
    @_cdecl("fragment_shifted")
    public func shifted(x: Float, y: Float) {
        Shader.result(Painter.Shifted(.init()).run(at: SIMD2(x, y), .taken))
    }

    @_expose(wasm, "kernel_encoding")
    @_cdecl("kernel_encoding")
    public func encoding(column: UInt32, row: UInt32) {
        Painter.Encoding(.init()).run(at: Shader.Place(column: column, row: row))
    }

    @_expose(wasm, "fragment_grit")
    @_cdecl("fragment_grit")
    public func grit(x: Float, y: Float) {
        Shader.result(Painter.Grit(.init()).run(at: SIMD2(x, y), .taken))
    }

    @_expose(wasm, "fragment_drift")
    @_cdecl("fragment_drift")
    public func drift(x: Float, y: Float) {
        Shader.result(Painter.Drift(.init()).run(at: SIMD2(x, y), .taken))
    }

#endif

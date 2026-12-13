#if CPU
    import Picture

    extension Picture.Renderer.CPU.Stage {
        struct Corner {
            var point: Point<3, Double>
            var distance: Double
            var normal: Vector<3, Double>
            var divisor: Double
            var place: Vector<3, Double>
        }
    }
#endif

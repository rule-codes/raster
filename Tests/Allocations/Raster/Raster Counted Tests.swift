#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Raster
    import Testing

    extension Allocations {
        @Test
        func `a kernel keeps one array of weights`() throws {
            let weights: [Double] = [1, 2, 1]
            let cascade = try Raster<Int>.Cascade<Double>(count: 3, radius: 1, end: 0.5)
            Self.record("Raster.Kernel.init(weights:)", expected: 1) {
                Benchmark.consume(try? Raster<Int>.Kernel<Double>(weights: weights))
            }
            Self.record("Raster.Cascade.kernel", expected: 1) {
                Benchmark.consume(cascade.kernel)
            }
        }
    }
#endif

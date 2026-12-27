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
                do { Benchmark.consume(try Raster<Int>.Kernel<Double>(weights: weights)) } catch {}
            }
            Self.record("Raster.Cascade.kernel", expected: 1) {
                Benchmark.consume(cascade.kernel)
            }
        }

        @Test
        func `a gaussian kernel keeps one array of weights`() {
            Self.record("Raster.Kernel.gaussian(deviation:radius:)", expected: 1) {
                do { Benchmark.consume(try Raster<Int>.Kernel<Double>.gaussian(deviation: 1.5)) } catch {}
            }
        }

        @Test
        func `reading a pixel or a row makes no allocation`() throws {
            let raster = try Raster<Int>(width: 2, height: 2, repeating: 1)
            Self.record("Raster.subscript(x:y:)", expected: 0) {
                Benchmark.consume(raster[x: .zero, y: .zero])
            }
            Self.record("Raster.row(_:)", expected: 0) {
                Benchmark.consume(raster.row(.zero))
            }
        }

        @Test
        func `a raster keeps one array of pixels`() throws {
            let raster = try Raster<Int>(width: 2, height: 2, repeating: 1)
            let tiles = [raster, raster]
            Self.record("Raster.Kernel.box(radius:)", expected: 1) {
                do { Benchmark.consume(try Raster<Int>.Kernel<Double>.box(radius: 1)) } catch {}
            }
            Self.record("Raster.init(width:height:repeating:)", expected: 1) {
                do { Benchmark.consume(try Raster<Int>(width: 2, height: 2, repeating: 1)) } catch {}
            }
            Self.record("Raster.init(width:height:_:)", expected: 1) {
                Benchmark.consume(Raster<Int>(width: 2, height: 2) { _, _ in 1 })
            }
            Self.record("Raster.map(_:)", expected: 1) {
                Benchmark.consume(raster.map { $0 + 1 })
            }
            Self.record("Raster.zip(_:_:)", expected: 1) {
                Benchmark.consume(raster.zip(raster) { $0 + $1 })
            }
            Self.record("Raster.means(against:tile:_:)", expected: 1) {
                Benchmark.consume(raster.means(against: raster, tile: 1) { Double($0 - $1) })
            }
            Self.record("Raster.init(tiling:columns:gap:fill:)", expected: 3) {
                do { Benchmark.consume(try Raster<Int>(tiling: tiles, columns: 2, gap: 1, fill: 0)) } catch {}
            }
        }

        @Test
        func `reading, moving and blurring pixels allocate the raster they answer and what they weigh with`() throws {
            let raster = try Raster<Double>(width: 4, height: 4, pixels: [Double](repeating: 1, count: 16))
            let kernel = try Raster<Double>.Kernel<Double>(weights: [1, 2, 1])
            let map = Matrix<2, 3, Double>(rows: [[1, 0, 0.5], [0, 1, 0]])
            func mix(_ from: Double, _ to: Double, _ parameter: Double) -> Double { from + (to - from) * parameter }
            Self.record("Raster.cropped(to:)", expected: 1) {
                do { Benchmark.consume(try raster.cropped(to: .init(x: 1, y: 1, width: 2, height: 2))) } catch {}
            }
            Self.record("Raster.sample(at:_:edge:mixing:)", expected: 0) {
                Benchmark.consume(raster.sample(at: Point(x: 1.25, y: 0.75), .bilinear, edge: .extend, mixing: mix))
            }
            Self.record("Raster.warped(width:height:_:edge:mixing:from:)", expected: 1) {
                Benchmark.consume(raster.warped(width: 3, height: 3, .bilinear, edge: .extend, mixing: mix) { (point: Point<2, Double>) in point })
            }
            Self.record("Raster.warped(by:width:height:_:edge:mixing:)", expected: 1) {
                Benchmark.consume(raster.warped(by: map, width: 3, height: 3, .bilinear, edge: .extend, mixing: mix))
            }
            Self.record("Raster.resampled(width:height:_:mixing:)", expected: 12) {
                Benchmark.consume(raster.resampled(width: 2, height: 2, .box, mixing: mix))
            }
            Self.record("Raster.convolved(horizontal:vertical:edge:mixing:)", expected: 6) {
                Benchmark.consume(raster.convolved(horizontal: kernel, vertical: kernel, edge: .extend, mixing: mix))
            }
        }

        @Test
        func `smoothing allocates two lines and a raster for each direction`() throws {
            let raster = try Raster<SIMD4<Float>>(width: 4, height: 4, pixels: [SIMD4<Float>](repeating: .one, count: 16))
            let cascade = try Raster<SIMD4<Float>>.Cascade<Float>(count: 2, radius: 1, end: 0.5)
            Self.record("Raster.smoothed(horizontal:vertical:edge:)", expected: 6) {
                Benchmark.consume(raster.smoothed(horizontal: cascade, vertical: cascade, edge: .extend))
            }
        }

        @Test
        func `drawing triangles and paths allocates what is kept for each pixel, triangle and side`() throws {
            let triangle: InlineArray<3, Point<3, Double>> = [Point(x: 0, y: 0, z: 0), Point(x: 4, y: 0, z: 0), Point(x: 0, y: 4, z: 0)]
            let triangles = [triangle]
            let region = Raster<Double>.Region(x: 0, y: 0, width: 4, height: 4)
            let path = Geometry<Double, Void>.Path(subpaths: [
                .init(start: .init([0, 0]), segments: [.line(.init(start: .init([0, 0]), end: .init([4, 0]))), .line(.init(start: .init([4, 0]), end: .init([0, 4])))], isClosed: true)
            ])
            Self.record("Raster.Facet.init(_:)", expected: 0) {
                Benchmark.consume(Raster<Double>.Facet<Double>(triangle))
            }
            Self.record(
                "Raster.fragments(of: some Swift::Sequence<InlineArray<3, Point<3, Scalar>>>, in: Region, empty: Pixel, _: (_ triangle: Ordinal, _ weights: InlineArray<3, Scalar>, _ depth: Scalar) throws(Failure) -> Pixel)",
                expected: 3
            ) {
                Benchmark.consume(Raster<Double>.fragments(of: triangles, in: region, empty: 0) { _, weights, depth in weights[0] + depth })
            }
            Self.record(
                "Raster.fragments(of: some Swift::Sequence<InlineArray<3, Point<3, Scalar>>>, in: Region, empty: Pixel, _: (_ triangle: Ordinal, _ depth: Scalar) throws(Failure) -> Pixel)",
                expected: 3
            ) {
                Benchmark.consume(Raster<Double>.fragments(of: triangles, in: region, empty: 0) { _, depth in depth })
            }
            Self.record(
                "Raster.fragments(of: some Swift::Sequence<InlineArray<3, Point<3, Scalar>>>, width: Cardinal, height: Cardinal, empty: Pixel, _: (_ triangle: Ordinal, _ weights: InlineArray<3, Scalar>, _ depth: Scalar) throws(Failure) -> Pixel)",
                expected: 3
            ) {
                Benchmark.consume(Raster<Double>.fragments(of: triangles, width: 4, height: 4, empty: 0) { _, weights, depth in weights[0] + depth })
            }
            Self.record(
                "Raster.fragments(of: some Swift::Sequence<InlineArray<3, Point<3, Scalar>>>, width: Cardinal, height: Cardinal, empty: Pixel, _: (_ triangle: Ordinal, _ depth: Scalar) throws(Failure) -> Pixel)",
                expected: 3
            ) {
                Benchmark.consume(Raster<Double>.fragments(of: triangles, width: 4, height: 4, empty: 0) { _, depth in depth })
            }
            Self.record("Raster.coverage(of:rule:in:tolerance:)", expected: 20) {
                do { Benchmark.consume(try Raster<Double>.coverage(of: path, rule: .nonzero, in: region, tolerance: 0.1)) } catch {}
            }
            Self.record("Raster.coverage(of:rule:width:height:tolerance:)", expected: 20) {
                do { Benchmark.consume(try Raster<Double>.coverage(of: path, rule: .nonzero, width: 4, height: 4, tolerance: 0.1)) } catch {}
            }
        }

        @Test
        func `reading a triangle at a point and the distance to an outline make no allocation`() throws {
            let triangle: InlineArray<3, Point<3, Double>> = [Point(x: 0, y: 0, z: 0), Point(x: 4, y: 0, z: 0), Point(x: 0, y: 4, z: 0)]
            let facet = try #require(Raster<Double>.Facet<Double>(triangle))
            Self.record("Raster.Facet.sample(x:y:)", expected: 0) {
                Benchmark.consume(facet.sample(x: 1, y: 1)?.depth)
            }
            Self.record("Raster.Facet.shares(_:over:)", expected: 0) {
                Benchmark.consume(Raster<Double>.Facet<Double>.shares([0.5, 0.25, 0.25], over: [1, 2, 1])?[0])
            }
            Self.record("Raster.outline(column:columns:reach:coverage:steps:)", expected: 0) {
                Benchmark.consume(Raster<Bool>.outline(column: 1, columns: 4, reach: 2, coverage: .covered) { _ in (0, 1) } as Double)
            }
        }
    }
#endif

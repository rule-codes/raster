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
        func `reading a pixel or a row makes no allocation`() {
            let raster = Raster<Int>(width: 2, height: 2, repeating: 1)
            Self.record("Raster.subscript(x:y:)", expected: 0) {
                Benchmark.consume(raster[x: .zero, y: .zero])
            }
            Self.record("Raster.row(_:)", expected: 0) {
                Benchmark.consume(raster.row(.zero))
            }
        }

        @Test
        func `a raster keeps one array of pixels`() {
            let raster = Raster<Int>(width: 2, height: 2, repeating: 1)
            let tiles = [raster, raster]
            Self.record("Raster.Kernel.box(radius:)", expected: 1) {
                Benchmark.consume(Raster<Int>.Kernel<Double>.box(radius: 1))
            }
            Self.record("Raster.init(width:height:repeating:)", expected: 1) {
                Benchmark.consume(Raster<Int>(width: 2, height: 2, repeating: 1))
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
    }
#endif

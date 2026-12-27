#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Raster_Pixel
    import Testing

    extension Allocations {
        @Test
        func `a raster read from a span keeps one array of pixels`() {
            let bytes = [UInt8](repeating: 255, count: 32)
            Self.record("Raster.init(width: Cardinal, height: Cardinal, stride: Cardinal?, bytes: Span.Raw)", expected: 1) {
                do { Benchmark.consume(try Raster<Pixel.BGRA>(width: 4, height: 2, bytes: bytes.span.bytes)) } catch {}
            }
        }
    }
#endif

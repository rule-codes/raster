#if Pixel
    import Numeric
    public import Pixel
    public import Raster
    public import Standard_Library_Extensions_Span

    extension Raster where Pixel == Pixel::Pixel.BGRA {
        public init(width: Cardinal, height: Cardinal, stride: Cardinal? = nil, bytes: [UInt8]) throws(Pixel::Pixel.BGRA.Error) {
            self = try bytes.span.bytes.withUnsafeBytes { source throws(Pixel::Pixel.BGRA.Error) in
                try unsafe Self.read(width: width, height: height, stride: stride, source)
            }
        }

        public init(width: Cardinal, height: Cardinal, stride: Cardinal? = nil, bytes: borrowing Span.Raw) throws(Pixel::Pixel.BGRA.Error) {
            self = try bytes.withUnsafeBytes { source throws(Pixel::Pixel.BGRA.Error) in
                try unsafe Self.read(width: width, height: height, stride: stride, source)
            }
        }

        static func read(width: Cardinal, height: Cardinal, stride: Cardinal?, _ source: UnsafeRawBufferPointer) throws(Pixel::Pixel.BGRA.Error) -> Self {
            guard let extent = Extent(width, height) else { throw .overflow }
            let (row, wide) = extent.columns.multipliedReportingOverflow(by: 4)
            guard !wide else { throw .overflow }
            guard let step = stride.map({ Int(exactly: $0) }) ?? row else { throw .overflow }
            guard step >= row else { throw .stride(Cardinal(step.magnitude), needed: Cardinal(row.magnitude)) }
            let (needed, long) = step.multipliedReportingOverflow(by: extent.rows)
            guard !long else { throw .overflow }
            guard source.count == needed else { throw .size(Cardinal(source.count.magnitude), needed: Cardinal(needed.magnitude)) }
            if let fault = unsafe fault(extent, step: step, source) {
                throw .premultiplied(x: Ordinal(fault.x.magnitude), y: Ordinal(fault.y.magnitude))
            }
            return Self(extent, valid: unsafe Self.pixels(extent, step: step, source))
        }

        static func pixels(_ extent: Extent, step: Int, _ source: UnsafeRawBufferPointer) -> [Pixel::Pixel.BGRA] {
            let row = extent.columns &* 4
            let (lines, length) = step == row ? (1, source.count) : (extent.rows, row)
            return unsafe [Pixel::Pixel.BGRA](unsafeUninitializedCapacity: extent.count) { pixels, count in
                if let target = UnsafeMutableRawPointer(pixels.baseAddress), let source = source.baseAddress {
                    for y in stride(from: 0, to: lines, by: 1) { unsafe (target + y &* row).copyMemory(from: source + y &* step, byteCount: length) }
                }
                count = extent.count
            }
        }

        static func fault(_ extent: Extent, step: Int, _ source: UnsafeRawBufferPointer) -> (x: Int, y: Int)? {
            for y in 0..<extent.rows {
                var wrapped: UInt32 = 0
                for x in 0..<extent.columns { wrapped |= unsafe excess(source, at: y &* step &+ x &* 4) }
                if wrapped & 0x8000_0000 != 0, let x = (0..<extent.columns).first(where: { unsafe excess(source, at: y &* step &+ $0 &* 4) & 0x8000_0000 != 0 }) {
                    return (x, y)
                }
            }
            return nil
        }

        static func excess(_ source: UnsafeRawBufferPointer, at offset: Int) -> UInt32 {
            let word = UInt32(littleEndian: unsafe source.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
            let alpha = word >> 24
            return (alpha &- (word & 0xFF)) | (alpha &- (word >> 8 & 0xFF)) | (alpha &- (word >> 16 & 0xFF))
        }

        public var bytes: [UInt8] { pixels.withUnsafeBytes { unsafe [UInt8]($0) } }

        public func psnr(against other: Self) -> Double? {
            psnr(against: other, peak: 255) { p, q in
                let blue = Int(p.blue) - Int(q.blue)
                let green = Int(p.green) - Int(q.green)
                let red = Int(p.red) - Int(q.red)
                return Double(blue * blue + green * green + red * red) / 3
            }
        }
    }
#endif

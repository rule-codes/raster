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
            guard let columns = Int(exactly: width), let rows = Int(exactly: height) else { throw .overflow }
            let (row, wide) = columns.multipliedReportingOverflow(by: 4)
            guard !wide else { throw .overflow }
            guard let step = stride.map({ Int(exactly: $0) }) ?? row else { throw .overflow }
            guard step >= row else { throw .stride(Cardinal(UInt(step)), needed: Cardinal(UInt(row))) }
            let (needed, long) = step.multipliedReportingOverflow(by: rows)
            guard !long else { throw .overflow }
            guard source.count == needed else { throw .size(Cardinal(UInt(source.count)), needed: Cardinal(UInt(needed))) }
            let pixels = try unsafe Self.pixels(columns: columns, rows: rows, step: step, source)
            do throws(Raster<Pixel::Pixel.BGRA>.Error) {
                return try Self(width: width, height: height, pixels: pixels)
            } catch {
                throw .overflow
            }
        }

        static func pixels(columns: Int, rows: Int, step: Int, _ source: UnsafeRawBufferPointer) throws(Pixel::Pixel.BGRA.Error) -> [Pixel::Pixel.BGRA] {
            guard columns > 0 else { return [] }
            if let fault = unsafe fault(columns: columns, rows: rows, step: step, source) {
                throw .premultiplied(x: Ordinal(UInt(fault.x)), y: Ordinal(UInt(fault.y)))
            }
            let row = columns * 4
            return unsafe [Pixel::Pixel.BGRA](unsafeUninitializedCapacity: columns * rows) { pixels, count in
                let target = UnsafeMutableRawBufferPointer(pixels)
                if step == row {
                    unsafe target.copyMemory(from: UnsafeRawBufferPointer(rebasing: source[0..<(row * rows)]))
                } else {
                    var y = 0
                    while y < rows {
                        let from = unsafe UnsafeRawBufferPointer(rebasing: source[(y * step)..<(y * step + row)])
                        unsafe UnsafeMutableRawBufferPointer(rebasing: target[(y * row)..<((y + 1) * row)]).copyMemory(from: from)
                        y += 1
                    }
                }
                count = columns * rows
            }
        }

        static func fault(columns: Int, rows: Int, step: Int, _ source: UnsafeRawBufferPointer) -> (x: Int, y: Int)? {
            var y = 0
            while y < rows {
                var wrapped: UInt32 = 0
                var x = 0
                while x < columns {
                    let word = UInt32(littleEndian: unsafe source.loadUnaligned(fromByteOffset: y * step + x * 4, as: UInt32.self))
                    let alpha = word >> 24
                    wrapped |= (alpha &- (word & 0xFF)) | (alpha &- (word >> 8 & 0xFF)) | (alpha &- (word >> 16 & 0xFF))
                    x += 1
                }
                if wrapped & 0x8000_0000 != 0 {
                    x = 0
                    while x < columns {
                        let offset = y * step + x * 4
                        let alpha = unsafe source[offset + 3]
                        if unsafe source[offset] > alpha || source[offset + 1] > alpha || source[offset + 2] > alpha { return (x, y) }
                        x += 1
                    }
                }
                y += 1
            }
            return nil
        }

        public var bytes: [UInt8] { pixels.withUnsafeBytes { unsafe [UInt8]($0) } }

        public func psnr(against other: Self) -> Double? {
            psnr(against: other, peak: 255) { p, q in
                let (blue, green, red) = (Int(p.blue) - Int(q.blue), Int(p.green) - Int(q.green), Int(p.red) - Int(q.red))
                return Double(blue * blue + green * green + red * red) / 3
            }
        }
    }
#endif

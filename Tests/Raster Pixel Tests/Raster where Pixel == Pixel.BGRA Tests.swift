#if Pixel
    import Raster_Pixel
    import Testing

    enum `Raster Pixel Tests` {}

    extension `Raster Pixel Tests` {
        @Suite
        struct `A raster of BGRA pixels is read from strided bytes` {}
    }

    extension `Raster Pixel Tests`.`A raster of BGRA pixels is read from strided bytes` {
        @Test func `a raster of BGRA pixels drops row padding, so rasters read at different strides are equal`() throws {
            let tight = try Raster<Pixel.BGRA>(width: 1, height: 2, bytes: [10, 20, 30, 255, 0, 0, 0, 0])
            let padded = try Raster<Pixel.BGRA>(width: 1, height: 2, stride: 8, bytes: [10, 20, 30, 255, 9, 9, 9, 9, 0, 0, 0, 0, 7, 7, 7, 7])
            #expect(tight == padded)
            #expect(padded.bytes == [10, 20, 30, 255, 0, 0, 0, 0])
            #expect(padded.width == 1 && padded.height == 2)
            #expect(padded[x: 0, y: 0] == Pixel.BGRA(blue: 10, green: 20, red: 30, alpha: 255))
            #expect(tight.psnr(against: padded) == Double.infinity)
        }

        @Test func `a BGRA pixel is never brighter than its alpha, and bytes that say otherwise or have the wrong size are refused`() {
            #expect(Pixel.BGRA(blue: 200, green: 0, red: 0, alpha: 100) == nil)
            #expect(Pixel.BGRA(blue: 100, green: 100, red: 100, alpha: 100) != nil)
            #expect(throws: Pixel.BGRA.Error.premultiplied(x: 0, y: 0)) { try Raster<Pixel.BGRA>(width: 1, height: 1, bytes: [200, 0, 0, 100]) }
            #expect(throws: Pixel.BGRA.Error.premultiplied(x: 1, y: 1)) {
                try Raster<Pixel.BGRA>(width: 2, height: 2, stride: 12, bytes: [0, 0, 0, 0, 0, 0, 0, 0, 9, 9, 9, 9] + [0, 0, 0, 0, 0, 0, 90, 80, 9, 9, 9, 9])
            }
            #expect(throws: Pixel.BGRA.Error.size(3, needed: 4)) { try Raster<Pixel.BGRA>(width: 1, height: 1, bytes: [0, 0, 0]) }
            #expect(throws: Pixel.BGRA.Error.stride(3, needed: 4)) { try Raster<Pixel.BGRA>(width: 1, height: 1, stride: 3, bytes: [0, 0, 0]) }
            #expect(throws: Pixel.BGRA.Error.size(4, needed: 16)) { try Raster<Pixel.BGRA>(width: 1, height: 2, stride: 8, bytes: [0, 0, 0, 0]) }
        }

        @Test func `a size or stride whose bytes cannot be counted is refused, not a trap`() {
            #expect(throws: Pixel.BGRA.Error.overflow) { try Raster<Pixel.BGRA>(width: .max, height: 1, bytes: []) }
            #expect(throws: Pixel.BGRA.Error.overflow) { try Raster<Pixel.BGRA>(width: Cardinal(UInt(Int.max)), height: 1, bytes: []) }
            #expect(throws: Pixel.BGRA.Error.overflow) { try Raster<Pixel.BGRA>(width: 1, height: 1, stride: .max, bytes: []) }
            #expect(throws: Pixel.BGRA.Error.overflow) { try Raster<Pixel.BGRA>(width: 1, height: Cardinal(UInt(Int.max)), bytes: []) }
            #expect(throws: Pixel.BGRA.Error.overflow) { try Raster<Pixel.BGRA>(width: 0, height: .max, bytes: []) }
        }

        @Test func `rows of no pixels are a raster of no pixels, whatever lies between them`() throws {
            let packed = try Raster<Pixel.BGRA>(width: 0, height: 3, bytes: [])
            #expect(packed.width == 0 && packed.height == 3 && packed.pixels.isEmpty)
            let padded = try Raster<Pixel.BGRA>(width: 0, height: 2, stride: 4, bytes: [9, 0, 0, 0, 9, 0, 0, 0])
            #expect(padded.width == 0 && padded.height == 2 && padded.pixels.isEmpty)
        }

        @Test func `every level above its alpha is refused at its own pixel, in any channel, at any stride`() throws {
            let alphas = Array(0...255)
            for alpha in alphas {
                for channel in [0, 1, 2] {
                    var row = [UInt8](repeating: 0, count: 256 * 4)
                    alphas.forEach { level in
                        row[level * 4 + channel] = UInt8(level)
                        row[level * 4 + 3] = UInt8(alpha)
                    }
                    let rows = [UInt8](repeating: 0, count: 256 * 4 + 8) + row + [9, 9, 9, 9, 9, 9, 9, 9]
                    if alpha == 255 {
                        let raster = try Raster<Pixel.BGRA>(width: 256, height: 2, stride: 1032, bytes: rows)
                        #expect(raster.pixels.allSatisfy { (pixel: Pixel.BGRA) in pixel.alpha == 0 || pixel.alpha == 255 })
                    } else {
                        #expect(throws: Pixel.BGRA.Error.premultiplied(x: Ordinal(UInt(alpha + 1)), y: 0)) { try Raster<Pixel.BGRA>(width: 256, height: 1, bytes: row) }
                        #expect(throws: Pixel.BGRA.Error.premultiplied(x: Ordinal(UInt(alpha + 1)), y: 1)) {
                            try Raster<Pixel.BGRA>(width: 256, height: 2, stride: 1032, bytes: rows)
                        }
                    }
                }
            }
        }

        @Test func `bytes in memory read as the same raster as an array of them`() throws {
            let bytes: [UInt8] = [10, 20, 30, 255, 9, 9, 9, 9, 0, 0, 0, 0, 7, 7, 7, 7]
            let array = try Raster<Pixel.BGRA>(width: 1, height: 2, stride: 8, bytes: bytes)
            #expect(try Raster<Pixel.BGRA>(width: 1, height: 2, stride: 8, bytes: bytes.span.bytes) == array)
            #expect(throws: Pixel.BGRA.Error.size(16, needed: 8)) { try Raster<Pixel.BGRA>(width: 1, height: 2, bytes: bytes.span.bytes) }
        }

        @Test func `PSNR of one channel off by one in 1920x1080 is 116.07 dB, alpha aside`() throws {
            var bytes = [UInt8](repeating: 255, count: 1920 * 1080 * 4)
            let a = try Raster<Pixel.BGRA>(width: 1920, height: 1080, bytes: bytes)
            bytes[0] = 254
            let b = try Raster<Pixel.BGRA>(width: 1920, height: 1080, bytes: bytes)
            let psnr = try #require(a.psnr(against: b))
            #expect(abs(psnr - 116.07) < 0.01, "\(psnr)")
        }

        @Test func `PSNR of rasters of different sizes is nil, not a trap`() throws {
            let one = try Raster<Pixel.BGRA>(width: 1, height: 1, bytes: [0, 0, 0, 255])
            let two = try Raster<Pixel.BGRA>(width: 2, height: 1, bytes: [0, 0, 0, 255, 0, 0, 0, 255])
            #expect(one.psnr(against: two) == nil)
            #expect(one.psnr(against: Raster<Pixel.BGRA>(width: 0, height: 0, repeating: one.pixels[0])) == nil)
        }

        @Test func `the molecule's operations apply to a raster of BGRA pixels`() throws {
            let raster = try Raster<Pixel.BGRA>(width: 2, height: 1, bytes: [0, 0, 0, 255, 100, 100, 100, 255])
            let alphas = raster.map(\.alpha)
            #expect(alphas.pixels == [255, 255])
            #expect(raster.reduce(0) { $0 + Int($1.red) } == 100)
        }
    }
#endif

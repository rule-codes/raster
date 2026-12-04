import Raster_CoreGraphics
import Testing

#if CoreGraphics && canImport(CoreGraphics)
    import CoreGraphics
#endif

enum `Raster CoreGraphics Tests` {}

#if CoreGraphics && canImport(CoreGraphics)
    extension `Raster CoreGraphics Tests` {
        /// Three by two opaque pixels of different levels, and one transparent pixel, as blue, green, red, alpha.
        static func raster() throws(Pixel.BGRA.Error) -> Raster<Pixel.BGRA> {
            let bytes: [UInt8] = [
                0, 0, 255, 255, 0, 255, 0, 255, 255, 0, 0, 255,
                17, 128, 240, 255, 0, 0, 0, 0, 64, 64, 64, 255,
            ]
            return try Raster<Pixel.BGRA>(width: 3, height: 2, bytes: bytes)
        }
    }

    extension `Raster CoreGraphics Tests` {
        @Suite
        struct `A raster of BGRA pixels is an sRGB image, and back` {}
    }

    extension `Raster CoreGraphics Tests`.`A raster of BGRA pixels is an sRGB image, and back` {
        typealias Tests = `Raster CoreGraphics Tests`

        @Test
        func `The image has the raster's size and is sRGB`() throws {
            let image = try #require(try Tests.raster().image)
            #expect(image.width == 3)
            #expect(image.height == 2)
            #expect(image.bitsPerComponent == 8)
            #expect(image.colorSpace?.name == CGColorSpace.sRGB)
        }

        @Test
        func `A raster made into an image and back is the same raster`() throws {
            let raster = try Tests.raster()
            let image = try #require(raster.image)
            #expect(Raster<Pixel.BGRA>(image: image) == raster)
        }
    }
#endif

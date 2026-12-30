# raster

Use this package when you need a grid of pixels as a value: a width, a height and one pixel per position, over a pixel type you choose.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €2,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/raster", branch: "main")`
- `.product(name: "Raster", package: "raster")`
- `.product(name: "Raster CoreGraphics", package: "raster")`, which needs `traits: ["CoreGraphics"]` on the `.package` line
- `.product(name: "Raster Pixel", package: "raster")`, which needs `traits: ["Pixel"]` on the `.package` line

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `Raster` (library)
- `Raster CoreGraphics` (library)
- `Raster Pixel` (library)

## Traits

- `CoreGraphics`
- `Pixel`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Raster

- `Raster` (struct)
- `Raster.Cascade` (struct)
- `Raster.Coverage` (enum)
- `Raster.Edge` (enum)
- `Raster.Error` (enum)
- `Raster.Facet` (struct)
- `Raster.Filter` (enum)
- `Raster.Kernel` (struct)
- `Raster.Kernel.Error` (enum)
- `Raster.Region` (struct)
- `Raster.Sampling` (enum)

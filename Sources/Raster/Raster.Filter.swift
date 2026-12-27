extension Raster {
    @frozen public enum Filter: Hashable {
        case nearest
        case box
        case triangle
    }
}

extension Raster.Filter {
    @inlinable
    internal func chains<Scalar: BinaryFloatingPoint>(from source: Int, to target: Int) -> [Raster.Chain<Scalar>] {
        let scale = Scalar(source) / Scalar(target)
        guard scale.isFinite, scale > 0 else {
            let chains: [Raster.Chain<Double>] = chains(from: source, to: target)
            return chains.map { chain in Raster.Chain(first: chain.first, rest: chain.rest.map { ($0.offset, Scalar($0.parameter)) }) }
        }
        let half: Scalar = 1 / 2
        return stride(from: 0, to: target, by: 1).map { index in
            let start = Scalar(index) * scale
            let end = Scalar(index &+ 1) * scale
            let centre = (Scalar(index) + half) * scale
            switch self {
            case .nearest:
                return Raster.Chain(first: Raster.whole(centre, .down, from: 0, to: source &- 1), rest: [])

            case .box:
                let first = Raster.whole(start, .down, from: 0, to: source &- 1)
                let past = Raster.whole(end, .up, from: first &+ 1, to: source)
                let weights = stride(from: first, to: past, by: 1).map { Swift.max(Swift.min(end, Scalar($0 &+ 1)) - Swift.max(start, Scalar($0)), 0) }
                return Raster.Chain(first: first, weights: weights)

            case .triangle:
                let radius = Swift.max(scale, 1)
                let first = Raster.whole(centre - radius - half, .up, from: 0, to: source &- 1)
                let last = Raster.whole(centre + radius - half, .down, from: first, to: source &- 1)
                let weights = stride(from: first, through: last, by: 1).map { Swift.max(Scalar(1) - (Scalar($0) + half - centre).magnitude / radius, 0) }
                return Raster.Chain(first: first, weights: weights)
            }
        }
    }
}

import AppKit

final class Stitcher {
    struct Config {
        var stripHeight: Int = 120
        var searchHeight: Int = 400
        var sampleStep: Int = 2
        var maxDiffThreshold: Double = 8.0
        var stopDiffThreshold: Double = 2.0
    }

    private var config = Config()

    func updateConfig(_ config: Config) {
        self.config = config
    }

    func merge(top: CGImage, bottom: CGImage) -> (CGImage?, Double) {
        let (overlap, bestDiff) = findOverlap(top: top, bottom: bottom)
        let width = top.width
        let height = top.height + bottom.height - overlap

        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return (nil, bestDiff) }

        ctx.draw(top, in: CGRect(x: 0, y: bottom.height - overlap, width: top.width, height: top.height))
        ctx.draw(bottom, in: CGRect(x: 0, y: 0, width: bottom.width, height: bottom.height))

        return (ctx.makeImage(), bestDiff)
    }

    private func findOverlap(top: CGImage, bottom: CGImage) -> (Int, Double) {
        let stripHeight = min(config.stripHeight, top.height, bottom.height)
        let searchHeight = min(config.searchHeight, bottom.height - stripHeight)

        guard
            let topGray = toGrayBytes(image: top),
            let bottomGray = toGrayBytes(image: bottom)
        else { return (stripHeight, config.maxDiffThreshold + 1) }

        let width = top.width
        let topStartY = top.height - stripHeight
        let sampleStep = max(1, config.sampleStep)

        var bestOffset = 0
        var bestDiff = Double.greatestFiniteMagnitude

        if searchHeight <= 0 {
            return (stripHeight, bestDiff)
        }

        for offset in 0...searchHeight {
            let diff = diffScore(
                top: topGray,
                bottom: bottomGray,
                width: width,
                topStartY: topStartY,
                bottomStartY: offset,
                stripHeight: stripHeight,
                step: sampleStep
            )
            if diff < bestDiff {
                bestDiff = diff
                bestOffset = offset
            }
        }

        if bestDiff > config.maxDiffThreshold {
            return (stripHeight, bestDiff)
        }
        return (bestOffset, bestDiff)
    }

    private func toGrayBytes(image: CGImage) -> [UInt8]? {
        let width = image.width
        let height = image.height
        let bytesPerRow = width

        var data = [UInt8](repeating: 0, count: width * height)
        guard let ctx = CGContext(
            data: &data,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceGray(),
            bitmapInfo: CGImageAlphaInfo.none.rawValue
        ) else { return nil }

        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return data
    }

    private func diffScore(
        top: [UInt8],
        bottom: [UInt8],
        width: Int,
        topStartY: Int,
        bottomStartY: Int,
        stripHeight: Int,
        step: Int
    ) -> Double {
        var total = 0.0
        var count = 0

        var y = 0
        while y < stripHeight {
            let topRow = (topStartY + y) * width
            let bottomRow = (bottomStartY + y) * width
            var x = 0
            while x < width {
                let t = top[topRow + x]
                let b = bottom[bottomRow + x]
                total += abs(Double(t) - Double(b))
                count += 1
                x += step
            }
            y += step
        }

        return total / Double(max(1, count))
    }
}

import CoreGraphics

/// One of the two marks in the quotation opening.
nonisolated enum QuotationMark: Sendable, CaseIterable { case opening, closing }

/// The outline of each quotation mark, drawn in a square 1,024 points wide.
nonisolated enum LaunchQuotationGeometry {
    /// The side of the square the outlines are drawn in.
    static let canvas: CGFloat = 1024

    static func path(for mark: QuotationMark) -> CGPath {
        let path = CGMutablePath()
        switch mark {
        case .opening:
            path.move(to: CGPoint(x: 690.169695656, y: 272.608999229))
            path.addCurve(to: CGPoint(x: 266.329891012, y: 329.120973182), control1: CGPoint(x: 552.814203410, y: 198.044589153), control2: CGPoint(x: 376.214284809, y: 219.236579385))
            path.addCurve(to: CGPoint(x: 255.341451633, y: 552.029314883), control1: CGPoint(x: 197.259700626, y: 398.191163568), control2: CGPoint(x: 191.765480936, y: 488.453344186))
            path.addCurve(to: CGPoint(x: 455.488026048, y: 557.523534573), control1: CGPoint(x: 313.423202639, y: 610.111065890), control2: CGPoint(x: 399.760940622, y: 613.250619998))
            path.addCurve(to: CGPoint(x: 453.918248993, y: 372.289842173), control1: CGPoint(x: 508.860445892, y: 504.151114729), control2: CGPoint(x: 507.290668837, y: 425.662262017))
            path.addCurve(to: CGPoint(x: 420.952930854, y: 348.743186360), control1: CGPoint(x: 443.714698141, y: 362.086291321), control2: CGPoint(x: 432.726258761, y: 354.237406049))
            path.addCurve(to: CGPoint(x: 690.169695656, y: 272.608999229), control1: CGPoint(x: 503.366226202, y: 294.585877989), control2: CGPoint(x: 595.198183874, y: 270.254333648))
            path.closeSubpath()
        case .closing:
            path.move(to: CGPoint(x: 333.830304344, y: 751.391000771))
            path.addCurve(to: CGPoint(x: 757.670108988, y: 694.879026818), control1: CGPoint(x: 471.185796590, y: 825.955410847), control2: CGPoint(x: 647.785715191, y: 804.763420615))
            path.addCurve(to: CGPoint(x: 768.658548367, y: 471.970685117), control1: CGPoint(x: 826.740299374, y: 625.808836432), control2: CGPoint(x: 832.234519064, y: 535.546655814))
            path.addCurve(to: CGPoint(x: 568.511973952, y: 466.476465427), control1: CGPoint(x: 710.576797361, y: 413.888934110), control2: CGPoint(x: 624.239059378, y: 410.749380002))
            path.addCurve(to: CGPoint(x: 570.081751007, y: 651.710157827), control1: CGPoint(x: 515.139554108, y: 519.848885271), control2: CGPoint(x: 516.709331163, y: 598.337737983))
            path.addCurve(to: CGPoint(x: 603.047069146, y: 675.256813640), control1: CGPoint(x: 580.285301859, y: 661.913708679), control2: CGPoint(x: 591.273741239, y: 669.762593951))
            path.addCurve(to: CGPoint(x: 333.830304344, y: 751.391000771), control1: CGPoint(x: 520.633773798, y: 729.414122011), control2: CGPoint(x: 428.801816126, y: 753.745666352))
            path.closeSubpath()
        }
        return path
    }
}

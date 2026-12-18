import Foundation

/// Equal padding at both ends keeps the thumb inside the track at every stop.
struct LevelScale {
    let stops: Int
    let width: CGFloat
    let inset: CGFloat
    var span: CGFloat { max(1, width - 2 * inset) }
    func x(_ value: Int) -> CGFloat {
        inset + CGFloat(max(0, min(stops - 1, value))) * span / CGFloat(max(1, stops - 1))
    }
    func step(at x: CGFloat) -> Int {
        let fraction = min(1, max(0, (x - inset) / span))
        return Int((fraction * CGFloat(max(0, stops - 1))).rounded())
    }
}

import AppKit

/// Translate continuous input into Paint's discrete zoom levels without scaling the bitmap.
struct ZoomGestures {
    private static let pointsPerWheelStep: CGFloat = 32
    private static let magnificationPerStep: CGFloat = 0.18

    private var wheelRemainder: CGFloat = 0
    private var pinchRemainder: CGFloat = 0
    private var zoomingWheel = false

    // nil passes ordinary scrolling to AppKit. Zero consumes a zoom event without stepping.
    mutating func wheel(delta: CGFloat, command: Bool, precise: Bool, inverted: Bool,
                        phase: NSEvent.Phase, momentum: NSEvent.Phase) -> Int? {
        if !momentum.isEmpty {
            let consume = zoomingWheel || command
            if !momentum.isDisjoint(with: [.ended, .cancelled]) { zoomingWheel = false }
            return consume ? 0 : nil
        }
        if phase.contains(.ended) && zoomingWheel {
            wheelRemainder = 0
            return 0
        }
        zoomingWheel = command
        guard command else {
            wheelRemainder = 0
            return nil
        }

        // Wheel direction should stay physical regardless of the natural scrolling setting.
        let movement = inverted ? -delta : delta
        if !precise {
            wheelRemainder = 0
            return movement == 0 ? 0 : (movement > 0 ? 1 : -1)
        }
        return Self.steps(movement / Self.pointsPerWheelStep, phase: phase, remainder: &wheelRemainder)
    }

    mutating func pinch(_ delta: CGFloat, phase: NSEvent.Phase) -> Int {
        Self.steps(delta / Self.magnificationPerStep, phase: phase, remainder: &pinchRemainder)
    }

    private static func steps(_ delta: CGFloat, phase: NSEvent.Phase, remainder: inout CGFloat) -> Int {
        if !phase.isDisjoint(with: [.began, .mayBegin, .ended, .cancelled]) {
            remainder = 0
        }
        guard phase.isDisjoint(with: [.ended, .cancelled]), delta.isFinite else { return 0 }
        if delta * remainder < 0 { remainder = 0 }
        remainder += delta
        let limit = CGFloat(Editor.scales.count - 1)
        let steps = Int(min(limit, max(-limit, remainder)))
        remainder.formTruncatingRemainder(dividingBy: 1)
        return steps
    }
}

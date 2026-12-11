//
//  ScrollPhysics.swift
//  ScrollView
//
//  The physics of the second variant, one axis at a time.
//  No UIKit in here, so it runs (and is tested) as plain Swift.
//

import CoreGraphics
import Foundation

enum ScrollPhysics {

    /// `UIScrollView.DecelerationRate.normal`: the velocity keeps this factor per millisecond.
    static let decelerationRate: CGFloat = 0.998

    /// How strongly the edge resists a pull, the constant UIScrollView is known to use.
    static let rubberBandConstant: CGFloat = 0.55

    /// Time the spring needs to bring the content back to the edge (critically damped).
    static let springResponse: CGFloat = 0.4

    // MARK: Rubber band

    /// How far the content moves when the finger pulls `overshoot` points beyond the edge.
    /// Grows slower and slower and never reaches `dimension`.
    static func rubberBand(_ overshoot: CGFloat, dimension: CGFloat, constant: CGFloat = rubberBandConstant) -> CGFloat {
        guard dimension > 0 else { return 0 }
        let distance = abs(overshoot)
        let moved = (1 - 1 / (distance * constant / dimension + 1)) * dimension
        return overshoot < 0 ? -moved : moved
    }

    /// Inverse of `rubberBand`: how far the finger has to pull to move the content `moved` points.
    /// Needed when the finger grabs content that is already beyond the edge.
    static func inverseRubberBand(_ moved: CGFloat, dimension: CGFloat, constant: CGFloat = rubberBandConstant) -> CGFloat {
        guard dimension > 0 else { return 0 }
        let distance = min(abs(moved), dimension * 0.999)
        let overshoot = dimension / constant * (1 / (1 - distance / dimension) - 1)
        return moved < 0 ? -overshoot : overshoot
    }

    /// The finger position `raw` as content offset: 1:1 inside `range`, rubber band outside.
    static func rubberBanded(_ raw: CGFloat, range: ClosedRange<CGFloat>, dimension: CGFloat) -> CGFloat {
        if raw < range.lowerBound { return range.lowerBound + rubberBand(raw - range.lowerBound, dimension: dimension) }
        if raw > range.upperBound { return range.upperBound + rubberBand(raw - range.upperBound, dimension: dimension) }
        return raw
    }

    /// Inverse of `rubberBanded`.
    static func unrubberBanded(_ offset: CGFloat, range: ClosedRange<CGFloat>, dimension: CGFloat) -> CGFloat {
        if offset < range.lowerBound { return range.lowerBound + inverseRubberBand(offset - range.lowerBound, dimension: dimension) }
        if offset > range.upperBound { return range.upperBound + inverseRubberBand(offset - range.upperBound, dimension: dimension) }
        return offset
    }

    // MARK: Deceleration

    /// Where a fling with `velocity` (points per second) comes to rest, ignoring the edges.
    static func restingOffset(from offset: CGFloat, velocity: CGFloat, rate: CGFloat = decelerationRate) -> CGFloat {
        offset + velocity / 1000 * rate / (1 - rate)
    }
}

/// The motion of the content along one axis after the finger lets go:
/// first it decelerates, and if it leaves the content it springs back to the edge.
struct AxisMotion: Equatable {

    enum Phase: Equatable {
        case resting
        case decelerating
        /// Springs back to `target`, the edge it went beyond.
        case bouncing(target: CGFloat)
    }

    var offset: CGFloat
    /// Points per second, in the direction of the offset.
    var velocity: CGFloat
    var phase: Phase
    /// The offsets where the content ends: `0...(contentSize - bounds)`.
    let range: ClosedRange<CGFloat>

    static let restingVelocity: CGFloat = 4
    static let restingDistance: CGFloat = 0.5

    /// The motion right after the finger lifts at `offset` with `velocity`.
    init(offset: CGFloat, velocity: CGFloat, range: ClosedRange<CGFloat>) {
        self.offset = offset
        self.velocity = velocity
        self.range = range
        if let edge = AxisMotion.edge(beyond: offset, in: range) {
            phase = .bouncing(target: edge)
        } else if abs(velocity) > AxisMotion.restingVelocity {
            phase = .decelerating
        } else {
            phase = .resting
            self.velocity = 0
        }
    }

    var isResting: Bool { phase == .resting }

    /// Moves the motion forward by `dt` seconds. Exact, so the frame rate doesn't matter.
    mutating func advance(by dt: CGFloat) {
        switch phase {
        case .resting:
            return

        case .decelerating:
            // v(t) = v0 · rate^(1000·t), the offset is its integral.
            let k = 1000 * log(ScrollPhysics.decelerationRate)
            let decay = exp(k * dt)
            offset += velocity * (decay - 1) / k
            velocity *= decay
            if let edge = AxisMotion.edge(beyond: offset, in: range) {
                // Ran out of content: the remaining speed carries it beyond the edge and the spring brings it back.
                phase = .bouncing(target: edge)
            } else if abs(velocity) < AxisMotion.restingVelocity {
                velocity = 0
                phase = .resting
            }

        case .bouncing(let target):
            // Critically damped spring: x(t) = (x0 + (v0 + ω·x0)·t) · e^(−ω·t)
            let omega = 2 * .pi / ScrollPhysics.springResponse
            let x0 = offset - target
            let b = velocity + omega * x0
            let decay = exp(-omega * dt)
            offset = target + (x0 + b * dt) * decay
            velocity = (velocity - omega * b * dt) * decay
            if abs(offset - target) < AxisMotion.restingDistance, abs(velocity) < AxisMotion.restingVelocity {
                offset = target
                velocity = 0
                phase = .resting
            }
        }
    }

    /// The edge `offset` went beyond, nil while it is inside the content.
    static func edge(beyond offset: CGFloat, in range: ClosedRange<CGFloat>) -> CGFloat? {
        if offset < range.lowerBound { return range.lowerBound }
        if offset > range.upperBound { return range.upperBound }
        return nil
    }
}

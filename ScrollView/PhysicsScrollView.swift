//
//  PhysicsScrollView.swift
//  ScrollView
//
//  Second variant (2026): same idea as `ScrollView` – the content offset is just `bounds.origin` –
//  but the motion comes from a display link and real physics instead of a Core Animation animation:
//  - the finger can stop the content anytime, it stays exactly where it is
//  - rubber band beyond the edges
//  - deceleration like UIScrollView (rate 0.998 per ms), so a fast swipe goes further and longer
//  - a fling that runs out of content overshoots and springs back
//  - both axes, an axis only scrolls when there is more content than space
//

import UIKit

final class PhysicsScrollView: UIView {

    var contentSize: CGSize = .zero {
        didSet { settleIfNeeded() }
    }

    var contentOffset: CGPoint {
        get { bounds.origin }
        set { bounds.origin = newValue }
    }

    private let pan = UIPanGestureRecognizer()
    private var displayLink: CADisplayLink?
    private var lastTimestamp: CFTimeInterval?
    private var motionX: AxisMotion?
    private var motionY: AxisMotion?
    /// The finger position at the start of the pan, before the rubber band (see `ScrollPhysics.unrubberBanded`).
    private var panStartRawOffset: CGPoint = .zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        pan.addTarget(self, action: #selector(handlePan(_:)))
        addGestureRecognizer(pan)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: Geometry

    private var rangeX: ClosedRange<CGFloat> { 0...max(0, contentSize.width - bounds.width) }
    private var rangeY: ClosedRange<CGFloat> { 0...max(0, contentSize.height - bounds.height) }
    private var scrollsX: Bool { contentSize.width > bounds.width }
    private var scrollsY: Bool { contentSize.height > bounds.height }

    // MARK: Pan

    @objc private func handlePan(_ sender: UIPanGestureRecognizer) {
        switch sender.state {
        case .began:
            stopMotion()
            panStartRawOffset = CGPoint(
                x: ScrollPhysics.unrubberBanded(contentOffset.x, range: rangeX, dimension: bounds.width),
                y: ScrollPhysics.unrubberBanded(contentOffset.y, range: rangeY, dimension: bounds.height)
            )
        case .changed:
            let translation = sender.translation(in: self)
            var offset = contentOffset
            if scrollsX {
                offset.x = ScrollPhysics.rubberBanded(panStartRawOffset.x - translation.x, range: rangeX, dimension: bounds.width)
            }
            if scrollsY {
                offset.y = ScrollPhysics.rubberBanded(panStartRawOffset.y - translation.y, range: rangeY, dimension: bounds.height)
            }
            contentOffset = offset
        case .ended, .cancelled:
            let velocity = sender.state == .ended ? sender.velocity(in: self) : .zero
            startMotion(velocity: CGPoint(x: scrollsX ? -velocity.x : 0, y: scrollsY ? -velocity.y : 0))
        default:
            break
        }
    }

    // MARK: Touches

    /// A finger down stops the content where it is – no jump, because there is no animation to remove.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        stopMotion()
    }

    /// Lifted without dragging: content stopped beyond the edge has to go back.
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesEnded(touches, with: event)
        settleIfNeeded()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesCancelled(touches, with: event)
        settleIfNeeded()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        settleIfNeeded()
    }

    // MARK: Motion

    private func settleIfNeeded() {
        // While the finger drags, the pan owns the offset (touchesCancelled arrives right when it begins).
        guard pan.state != .began, pan.state != .changed, displayLink == nil else { return }
        if !rangeX.contains(contentOffset.x) || !rangeY.contains(contentOffset.y) {
            startMotion(velocity: .zero)
        }
    }

    private func startMotion(velocity: CGPoint) {
        motionX = AxisMotion(offset: contentOffset.x, velocity: velocity.x, range: rangeX)
        motionY = AxisMotion(offset: contentOffset.y, velocity: velocity.y, range: rangeY)
        guard motionX?.isResting == false || motionY?.isResting == false else {
            stopMotion()
            return
        }
        guard displayLink == nil else { return }
        lastTimestamp = nil
        // The display link retains its target; it is invalidated as soon as the content rests.
        let link = CADisplayLink(target: self, selector: #selector(step(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    private func stopMotion() {
        displayLink?.invalidate()
        displayLink = nil
        motionX = nil
        motionY = nil
    }

    @objc private func step(_ link: CADisplayLink) {
        let now = link.targetTimestamp
        let dt = CGFloat(min(now - (lastTimestamp ?? link.timestamp), 1.0 / 30.0))
        lastTimestamp = now

        motionX?.advance(by: dt)
        motionY?.advance(by: dt)
        contentOffset = CGPoint(x: motionX?.offset ?? contentOffset.x, y: motionY?.offset ?? contentOffset.y)

        if motionX?.isResting != false, motionY?.isResting != false {
            stopMotion()
        }
    }
}

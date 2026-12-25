import UIKit

/// Slides from one tab to the next in the tab bar's order, with the same timing as Android.
final class TabSlide {
    private static let duration: TimeInterval = 0.28
    private static let easeStart = CGPoint(x: 0.4, y: 0)
    private static let easeEnd = CGPoint(x: 0.2, y: 1)

    private var running: UIViewPropertyAnimator?

    func slide(_ screens: UIView, towardsRight: Bool, switching switchTab: () -> Void) {
        finish()
        guard !UIAccessibility.isReduceMotionEnabled,
              let container = screens.superview,
              let left = screens.snapshotView(afterScreenUpdates: false) else { return switchTab() }
        left.frame = screens.frame
        left.isUserInteractionEnabled = false
        container.insertSubview(left, aboveSubview: screens)
        switchTab()

        let distance = towardsRight ? screens.bounds.width : -screens.bounds.width
        screens.transform = CGAffineTransform(translationX: distance, y: 0)
        let animator = UIViewPropertyAnimator(duration: Self.duration, controlPoint1: Self.easeStart, controlPoint2: Self.easeEnd) {
            screens.transform = .identity
            left.transform = CGAffineTransform(translationX: -distance, y: 0)
        }
        animator.addCompletion { [weak self] _ in
            left.removeFromSuperview()
            self?.running = nil
        }
        running = animator
        animator.startAnimation()
    }

    // A second tap lands the slide under way at once, so the next one starts from a still screen.
    private func finish() {
        guard let running, running.state == .active else { return }
        running.stopAnimation(false)
        running.finishAnimation(at: .end)
    }
}

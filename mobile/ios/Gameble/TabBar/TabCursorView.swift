import UIKit

final class TabCursorView: UIView {
    private static let accentHeight: CGFloat = 3
    private static let duration: TimeInterval = 0.26
    private static let easeStart = CGPoint(x: 0.16, y: 1)
    private static let easeEnd = CGPoint(x: 0.3, y: 1)

    private var running: UIViewPropertyAnimator?

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = Palette.raised
        let accent = UIView(frame: CGRect(x: 0, y: 0, width: 0, height: Self.accentHeight))
        accent.autoresizingMask = .flexibleWidth
        accent.backgroundColor = Palette.accent
        addSubview(accent)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func place(at target: CGRect) {
        guard running == nil else { return }
        frame = target
    }

    func slide(to target: CGRect) {
        running?.stopAnimation(true)
        running = nil
        guard window != nil, !UIAccessibility.isReduceMotionEnabled else { return place(at: target) }
        let animator = UIViewPropertyAnimator(duration: Self.duration, controlPoint1: Self.easeStart, controlPoint2: Self.easeEnd) {
            self.frame = target
        }
        animator.addCompletion { [weak self] _ in
            self?.running = nil
            self?.superview?.setNeedsLayout()
        }
        running = animator
        animator.startAnimation()
    }
}

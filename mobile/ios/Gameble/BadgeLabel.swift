import UIKit

final class BadgeLabel: UILabel {
    static let height: CGFloat = 17

    private static let sidePadding: CGFloat = 3

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        font = Typeface.bold(11)
        textAlignment = .center
        isHidden = true
        setContentCompressionResistancePriority(.required, for: .horizontal)
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: Self.height),
            widthAnchor.constraint(greaterThanOrEqualToConstant: Self.height)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + Self.sidePadding * 2, height: size.height)
    }

    func show(_ value: String, background: UIColor, color: UIColor) {
        text = value.isEmpty ? nil : value
        isHidden = value.isEmpty
        backgroundColor = background
        textColor = color
    }
}

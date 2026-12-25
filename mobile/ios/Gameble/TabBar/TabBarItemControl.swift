import UIKit

final class TabBarItemControl: UIControl {
    private static let iconSide: CGFloat = 22
    private static let iconTop: CGFloat = 10
    private static let labelBottom: CGFloat = 8
    private static let badgeTop: CGFloat = 5
    private static let badgeShift: CGFloat = 6
    private static let badgeMargin: CGFloat = 2

    private let icon = UIImageView()
    private let label = UILabel()
    private let badge = BadgeLabel()

    init(title: String, image: UIImage?) {
        super.init(frame: .zero)
        icon.image = image
        icon.contentMode = .scaleAspectFit
        label.text = title.uppercased()
        label.font = Typeface.bold(11)
        label.textAlignment = .center
        layOut()
        isAccessibilityElement = true
        accessibilityLabel = title
        renderSelection()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isSelected: Bool {
        didSet { renderSelection() }
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.7 : 1 }
    }

    func showBadge(_ value: String, background: UIColor, color: UIColor) {
        badge.show(value, background: background, color: color)
        accessibilityValue = value.isEmpty ? nil : value
    }

    private func renderSelection() {
        let color = isSelected ? Palette.accent : Palette.muted
        icon.tintColor = color
        label.textColor = color
        accessibilityTraits = isSelected ? [.button, .selected] : .button
    }

    private func layOut() {
        [icon, label, badge].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            $0.isUserInteractionEnabled = false
            addSubview($0)
        }
        let besideIcon = badge.leadingAnchor.constraint(equalTo: centerXAnchor, constant: Self.badgeShift)
        besideIcon.priority = .defaultHigh
        NSLayoutConstraint.activate([
            icon.topAnchor.constraint(equalTo: topAnchor, constant: Self.iconTop),
            icon.centerXAnchor.constraint(equalTo: centerXAnchor),
            icon.widthAnchor.constraint(equalToConstant: Self.iconSide),
            icon.heightAnchor.constraint(equalToConstant: Self.iconSide),
            label.leadingAnchor.constraint(equalTo: leadingAnchor),
            label.trailingAnchor.constraint(equalTo: trailingAnchor),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Self.labelBottom),
            badge.topAnchor.constraint(equalTo: topAnchor, constant: Self.badgeTop),
            badge.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -Self.badgeMargin),
            besideIcon
        ])
    }
}

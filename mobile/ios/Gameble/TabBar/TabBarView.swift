import HotwireNative
import UIKit

final class TabBarView: UIView {
    private static let itemHeight: CGFloat = 58
    private static let rule: CGFloat = 2

    var onSelect: ((Int) -> Void)?

    private let items: [TabBarItemControl]
    private let row: UIStackView
    private let cursor = TabCursorView()
    private var selected = 0

    init(tabs: [HotwireTab]) {
        items = tabs.map { TabBarItemControl(title: $0.title, image: $0.image) }
        row = UIStackView(arrangedSubviews: items)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = Palette.steamBar
        accessibilityTraits = .tabBar
        accessibilityContainerType = .semanticGroup
        layOut()
        for (index, item) in items.enumerated() {
            item.addAction(UIAction { [weak self] _ in self?.onSelect?(index) }, for: .touchUpInside)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        cursor.place(at: selectedFrame)
    }

    func select(_ index: Int) {
        for (position, item) in items.enumerated() { item.isSelected = position == index }
        guard index != selected else { return }
        selected = index
        cursor.slide(to: selectedFrame)
    }

    private var selectedFrame: CGRect {
        let width = row.frame.width / CGFloat(items.count)
        return CGRect(x: row.frame.minX + width * CGFloat(selected), y: 0, width: width, height: Self.itemHeight)
    }

    func showBadge(_ value: String, at index: Int, background: UIColor, color: UIColor) {
        guard items.indices.contains(index) else { return }
        items[index].showBadge(value, background: background, color: color)
    }

    private func layOut() {
        let rule = UIView()
        rule.translatesAutoresizingMaskIntoConstraints = false
        rule.backgroundColor = Palette.line
        addSubview(rule)
        addSubview(cursor)
        row.translatesAutoresizingMaskIntoConstraints = false
        row.distribution = .fillEqually
        addSubview(row)
        NSLayoutConstraint.activate([
            rule.topAnchor.constraint(equalTo: topAnchor),
            rule.leadingAnchor.constraint(equalTo: leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: trailingAnchor),
            rule.heightAnchor.constraint(equalToConstant: Self.rule),
            row.topAnchor.constraint(equalTo: topAnchor),
            row.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor),
            row.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor),
            row.heightAnchor.constraint(equalToConstant: Self.itemHeight)
        ])
    }
}

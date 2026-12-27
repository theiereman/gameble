import HotwireNative
import UIKit
import WebKit

final class ShellViewController: UIViewController {
    let tabs: HotwireTabBarController

    private let tabBar: TabBarView
    private let tabSlide = TabSlide()
    private let topBar = TopBarView()
    private let statusBackdrop = UIView()
    private let pullBeam = PullBeamView()
    private var barShown = true
    private var arenaShown = false
    private lazy var screensAboveTabBar = tabs.view.bottomAnchor.constraint(equalTo: tabBar.topAnchor)
    private lazy var screensToScreenEdge = tabs.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)

    private static let slideDuration: TimeInterval = 0.2
    private static let layerDuration: TimeInterval = 0.26

    init(tabs: HotwireTabBarController, tabBar: TabBarView) {
        self.tabs = tabs
        self.tabBar = tabBar
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Palette.ground
        layOutTabs()

        statusBackdrop.translatesAutoresizingMaskIntoConstraints = false
        statusBackdrop.backgroundColor = Palette.steamBar
        view.addSubview(pullBeam)
        view.addSubview(topBar)
        view.addSubview(statusBackdrop)
        NSLayoutConstraint.activate([
            pullBeam.topAnchor.constraint(equalTo: topBar.bottomAnchor),
            pullBeam.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pullBeam.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pullBeam.heightAnchor.constraint(equalToConstant: PullBeamView.height),
            statusBackdrop.topAnchor.constraint(equalTo: view.topAnchor),
            statusBackdrop.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            statusBackdrop.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            statusBackdrop.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            topBar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            topBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        tabBar.onSelect = { [weak self] index in self?.tabTapped(index) }
        topBar.onBack = { [weak self] in self?.goBack() }
        topBar.onCapsules = { TopBarNavigation.shared.open("/booster") }
        topBar.onBell = { [weak self] in self?.togglePanel("bell") }
        topBar.onMenu = { [weak self] in self?.togglePanel("menu") }
        render(TopBarStore.shared.state)
        TopBarStore.shared.onChange = { [weak self] state in self?.render(state) }
    }

    // From iOS 26 the system's tab bar is a floating glass capsule, which cannot be drawn as the flat bar of the web and Android.
    private func layOutTabs() {
        addChild(tabs)
        tabs.tabBar.isHidden = true
        tabs.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tabs.view)
        view.addSubview(tabBar)
        NSLayoutConstraint.activate([
            tabs.view.topAnchor.constraint(equalTo: view.topAnchor),
            tabs.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabs.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            screensAboveTabBar,
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabBar.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        tabs.didMove(toParent: self)
        tabBar.select(tabs.selectedIndex)
    }

    func select(tab index: Int, sliding: Bool) {
        let current = tabs.selectedIndex
        tabBar.select(index)
        guard index != current else { return }
        if sliding {
            tabSlide.slide(tabs.view, towardsRight: index > current) { tabs.selectedIndex = index }
        } else {
            tabs.selectedIndex = index
        }
    }

    func setTabBarShown(_ shown: Bool) {
        guard tabBar.isHidden == shown else { return }
        tabBar.isHidden = !shown
        NSLayoutConstraint.deactivate([shown ? screensToScreenEdge : screensAboveTabBar])
        NSLayoutConstraint.activate([shown ? screensAboveTabBar : screensToScreenEdge])
    }

    var orientations: UIInterfaceOrientationMask {
        arenaShown ? .landscape : .portrait
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { orientations }
    override var prefersStatusBarHidden: Bool { arenaShown }
    override var prefersHomeIndicatorAutoHidden: Bool { arenaShown }

    // A season duel takes the whole screen on its side: no bars of the app or the system, and the phone held landscape.
    func showArena(_ shown: Bool) {
        arenaShown = shown
        topBar.isHidden = shown
        pullBeam.isHidden = shown
        statusBackdrop.isHidden = shown
        setTabBarShown(!shown)
        setNeedsStatusBarAppearanceUpdate()
        setNeedsUpdateOfHomeIndicatorAutoHidden()
        setNeedsUpdateOfSupportedInterfaceOrientations()
        view.window?.windowScene?.requestGeometryUpdate(.iOS(interfaceOrientations: orientations))
    }

    private func tabTapped(_ index: Int) {
        guard index == tabs.selectedIndex else { return select(tab: index, sliding: true) }
        let stack = tabs.activeNavigator.rootViewController
        if stack.viewControllers.count > 1 {
            stack.popToRootViewController(animated: true)
        } else {
            setBarShown(true)
            tabs.activeNavigator.activeWebView.scrollView.setContentOffset(.zero, animated: true)
        }
    }

    private func render(_ state: TopBarState) {
        topBar.render(state)
        Tabs.showBadges(of: state, on: tabBar)
    }

    func showBalance(_ amount: String, name: String) {
        topBar.showBalance(amount, name: name)
    }

    func screenWillAppear(_ screen: UIViewController) {
        topBar.show(leftSide(of: screen))
        topBar.hideBalance()
        setBarShown(true)
    }

    func refreshLeftSide() {
        guard let screen = activeStack.topViewController else { return }
        topBar.show(leftSide(of: screen))
    }

    func setBarShown(_ shown: Bool) {
        guard shown != barShown else { return }
        barShown = shown
        if !shown { sendPanel(nil) }
        let move = { [topBar] in
            topBar.transform = shown ? .identity : CGAffineTransform(translationX: 0, y: -TopBarView.height)
        }
        if UIAccessibility.isReduceMotionEnabled {
            move()
        } else {
            UIView.animate(withDuration: Self.slideDuration, delay: 0, options: [.curveEaseOut, .beginFromCurrentState], animations: move)
        }
    }

    func showPull(progress: CGFloat) {
        if progress > 0 { setBarShown(true) }
        pullBeam.show(.pulling(progress))
    }

    func showRefreshing(_ refreshing: Bool) {
        if refreshing {
            setBarShown(true)
            pullBeam.show(.refreshing)
        } else {
            pullBeam.fadeOut()
        }
    }

    func setBarDimmed(_ dimmed: Bool) {
        topBar.setDimmed(dimmed)
        if dimmed { setBarShown(true) }
    }

    func showLayer(_ layer: UIViewController) {
        addChild(layer)
        view.insertSubview(layer.view, belowSubview: pullBeam)
        pinToEdges(layer.view)
        view.layoutIfNeeded()
        layer.view.transform = CGAffineTransform(translationX: 0, y: view.bounds.height)
        UIView.animate(withDuration: Self.layerDuration, delay: 0, options: .curveEaseOut) {
            layer.view.transform = .identity
        } completion: { _ in
            layer.didMove(toParent: self)
        }
    }

    func hideLayer(_ layer: UIViewController, animated: Bool, finished: (() -> Void)?) {
        layer.willMove(toParent: nil)
        let remove = {
            layer.view.removeFromSuperview()
            layer.removeFromParent()
            finished?()
        }
        revealTabs()
        guard animated else { return remove() }
        UIView.animate(withDuration: Self.layerDuration, delay: 0, options: .curveEaseIn) {
            layer.view.transform = CGAffineTransform(translationX: 0, y: self.view.bounds.height)
        } completion: { _ in
            remove()
        }
    }

    private var activeStack: UINavigationController {
        TopBarNavigation.shared.layerStack ?? tabs.activeNavigator.rootViewController
    }

    // The tabs never left the screen, so UIKit does not tell their top screen it is back on view.
    private func revealTabs() {
        let screen = tabs.activeNavigator.rootViewController.topViewController as? GamebleWebViewController
        screen?.revealed()
    }

    private func leftSide(of screen: UIViewController) -> TopBarView.Left {
        let stack = screen.navigationController?.viewControllers ?? []
        if let index = stack.firstIndex(of: screen), index > 0 {
            return .back(backLabel(of: stack[index - 1]))
        }
        guard TopBarNavigation.shared.isLayer(screen.navigationController) else { return .home }
        return .back(backLabel(of: tabs.activeNavigator.rootViewController.topViewController))
    }

    private func backLabel(of screen: UIViewController?) -> String {
        let url = (screen as? Visitable)?.currentVisitableURL
        return url.flatMap(ScreenLabels.label(for:)) ?? Gameble.text("Back", "Retour")
    }

    private func goBack() {
        if activeStack.viewControllers.count > 1 {
            activeStack.popViewController(animated: true)
        } else {
            TopBarNavigation.shared.closeLayer()
        }
    }

    private func togglePanel(_ panel: String) {
        guard (activeStack.topViewController as? GamebleWebViewController)?.pageIsReady == true else { return }
        sendPanel(panel)
    }

    private func sendPanel(_ panel: String?) {
        let wanted = panel.map { "'\($0)'" } ?? "null"
        activeWebView.evaluateJavaScript("window.dispatchEvent(new CustomEvent('gameble:top-bar-panel', { detail: { panel: \(wanted) } }))")
    }

    private var activeWebView: WKWebView {
        TopBarNavigation.shared.layerWebView ?? tabs.activeNavigator.activeWebView
    }

    private func pinToEdges(_ child: UIView) {
        child.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            child.topAnchor.constraint(equalTo: view.topAnchor),
            child.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            child.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            child.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }
}

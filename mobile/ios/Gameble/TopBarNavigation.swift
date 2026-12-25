import HotwireNative
import UIKit
import WebKit

final class TopBarNavigation {
    static let shared = TopBarNavigation()

    weak var shell: ShellViewController?
    private var layer: Navigator?

    var layerStack: UINavigationController? {
        layer?.rootViewController
    }

    var layerWebView: WKWebView? {
        layer?.activeWebView
    }

    func open(_ path: String) {
        guard let url = URL(string: path, relativeTo: Gameble.rootURL)?.absoluteURL else { return }
        let destination = Tabs.destination(of: path)
        guard let tab = destination.tab else { return openAboveTabs(url) }
        closeLayer { [weak self] in
            self?.show(tab: tab, visiting: destination.atRoot ? nil : url)
        }
    }

    func isLayer(_ viewController: UIViewController?) -> Bool {
        viewController != nil && viewController === layer?.rootViewController
    }

    // A screen under the layer is still in the window, yet not on view.
    func isOnView(_ viewController: UIViewController) -> Bool {
        guard viewController.viewIfLoaded?.window != nil else { return false }
        return layer == nil || isLayer(viewController.navigationController)
    }

    func closeLayer(animated: Bool = true, then finished: (() -> Void)? = nil) {
        guard let layer else {
            finished?()
            return
        }
        self.layer = nil
        shell?.hideLayer(layer.rootViewController, animated: animated, finished: finished)
    }

    private func openAboveTabs(_ url: URL) {
        if let layer {
            layer.route(url)
            return
        }
        let navigator = Navigator(configuration: .init(name: "layer", startLocation: url), delegate: TabRouting.shared)
        navigator.start()
        layer = navigator
        shell?.showLayer(navigator.rootViewController)
    }

    private func show(tab: Int, visiting url: URL?) {
        guard let shell else { return }
        // A screen inside the tab is pushed with its own animation, which a slide would double.
        shell.select(tab: tab, sliding: url == nil)
        let navigator = shell.tabs.activeNavigator
        navigator.clearAll()
        if let url { navigator.route(url) }
    }
}

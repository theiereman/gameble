import HotwireNative
import UIKit

final class ArenaComponent: BridgeComponent {
    override class var name: String { "arena" }

    private var entered = false

    override func onReceive(message: Message) {
        switch message.event {
        case "enter": show(true)
        case "leave": show(false)
        default: break
        }
    }

    override func onViewDidAppear() {
        if entered { shell?.showArena(true) }
    }

    override func onViewWillDisappear() {
        if entered { shell?.showArena(false) }
    }

    private var shell: ShellViewController? {
        TopBarNavigation.shared.shell
    }

    private func show(_ shown: Bool) {
        entered = shown
        shell?.showArena(shown)
    }
}

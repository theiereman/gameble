import HotwireNative
import UIKit

final class BalanceComponent: BridgeComponent {
    override class var name: String { "balance" }

    override func onReceive(message: Message) {
        guard message.event == "show",
              let screen = delegate?.destination as? UIViewController,
              TopBarNavigation.shared.isOnView(screen),
              let balance: Balance = message.data() else { return }
        TopBarNavigation.shared.shell?.showBalance(balance.amount, name: balance.name)
    }

    private struct Balance: Decodable {
        let amount: String
        let name: String
    }
}

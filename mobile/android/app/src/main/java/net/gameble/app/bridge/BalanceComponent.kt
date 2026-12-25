package net.gameble.app.bridge

import dev.hotwire.core.bridge.BridgeComponent
import dev.hotwire.core.bridge.BridgeDelegate
import dev.hotwire.core.bridge.Message
import dev.hotwire.navigation.destinations.HotwireDestination
import kotlinx.serialization.Serializable
import net.gameble.app.GamebleActivity

class BalanceComponent(name: String, private val delegate: BridgeDelegate<HotwireDestination>) :
    BridgeComponent<HotwireDestination>(name, delegate) {

    override fun onReceive(message: Message) {
        if (message.event != "show") return
        val balance = message.data<Balance>() ?: return
        val host = delegate.destination.fragment.activity as? GamebleActivity
        host?.balanceReported(delegate.destination.navigator, balance.amount, balance.name)
    }

    @Serializable
    data class Balance(val amount: String, val name: String)
}

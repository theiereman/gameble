package net.gameble.app.bridge

import dev.hotwire.core.bridge.BridgeComponent
import dev.hotwire.core.bridge.BridgeDelegate
import dev.hotwire.core.bridge.Message
import dev.hotwire.navigation.destinations.HotwireDestination
import net.gameble.app.GamebleActivity

class ArenaComponent(name: String, private val delegate: BridgeDelegate<HotwireDestination>) :
    BridgeComponent<HotwireDestination>(name, delegate) {

    private var entered = false

    private val host: GamebleActivity?
        get() = delegate.destination.fragment.activity as? GamebleActivity

    override fun onReceive(message: Message) {
        when (message.event) {
            "enter" -> show(true)
            "leave" -> show(false)
        }
    }

    override fun onStart() {
        if (entered) host?.showArena(true)
    }

    override fun onStop() {
        if (entered) host?.showArena(false)
    }

    private fun show(shown: Boolean) {
        entered = shown
        host?.showArena(shown)
    }
}

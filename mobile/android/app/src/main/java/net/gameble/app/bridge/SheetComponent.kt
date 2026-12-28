package net.gameble.app.bridge

import dev.hotwire.core.bridge.BridgeComponent
import dev.hotwire.core.bridge.BridgeDelegate
import dev.hotwire.core.bridge.Message
import dev.hotwire.navigation.destinations.HotwireDestination
import dev.hotwire.navigation.destinations.HotwireDialogDestination
import net.gameble.app.GamebleWebFragment

class SheetComponent(name: String, private val delegate: BridgeDelegate<HotwireDestination>) :
    BridgeComponent<HotwireDestination>(name, delegate) {

    override fun onReceive(message: Message) {
        when (message.event) {
            "shown" -> (delegate.destination.fragment as? GamebleWebFragment)?.sheetChanged(true)
            "hidden" -> (delegate.destination.fragment as? GamebleWebFragment)?.sheetChanged(false)
            "close" -> (delegate.destination as? HotwireDialogDestination)?.closeDialog()
        }
    }
}

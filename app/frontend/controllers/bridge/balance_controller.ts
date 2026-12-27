import { BridgeComponent } from "@hotwired/hotwire-native-bridge"
import { onGameble } from "../../lib/events"
import { readBalance } from "../../lib/native_top_bar"

export default class extends BridgeComponent {
  static component = "balance"

  private stopListening?: () => void
  private observer?: MutationObserver

  connect(): void {
    super.connect()
    this.stopWatching()
    this.stopListening = onGameble("gameble:screen-shown", this.show)
    this.observer = new MutationObserver(this.show)
    this.observer.observe(this.element, { subtree: true, childList: true, characterData: true })
    this.show()
  }

  disconnect(): void {
    this.stopWatching()
    super.disconnect()
  }

  private readonly show = (): void => {
    this.send("show", readBalance(this.element))
  }

  private stopWatching(): void {
    this.stopListening?.()
    this.observer?.disconnect()
  }
}

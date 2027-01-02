import { BridgeComponent } from "@hotwired/hotwire-native-bridge"

import { onGameble } from "../../lib/events"

export default class extends BridgeComponent {
  static component = "sheet"
  static values = { tabsAway: Boolean }

  declare readonly tabsAwayValue: boolean

  private stopListening?: () => void

  connect(): void {
    super.connect()
    this.stopListening = onGameble("gameble:sheet-shown", ({ shown }) => this.showTabs(!shown && !this.tabsAwayValue))
    if (this.tabsAwayValue) this.showTabs(false)
  }

  disconnect(): void {
    this.stopListening?.()
    if (this.tabsAwayValue) this.showTabs(true)
    super.disconnect()
  }

  private showTabs(shown: boolean): void {
    this.send(shown ? "hidden" : "shown")
  }
}

import { BridgeComponent } from "@hotwired/hotwire-native-bridge"
import { onGameble } from "../../lib/events"

export default class extends BridgeComponent {
  static component = "back"
  static values = { label: String }

  declare readonly labelValue: string

  private stopListening?: () => void

  connect(): void {
    super.connect()
    this.stopListening?.()
    this.stopListening = onGameble("gameble:screen-replaced", ({ bar }) => this.name(bar.dataset.screenLabel ?? ""))
    this.name(this.labelValue)
  }

  disconnect(): void {
    this.stopListening?.()
    super.disconnect()
  }

  private name(label: string): void {
    if (label !== "") this.send("screen", { label })
  }
}

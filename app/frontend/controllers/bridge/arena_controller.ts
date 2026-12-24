import { BridgeComponent } from "@hotwired/hotwire-native-bridge"

export default class extends BridgeComponent {
  static component = "arena"

  connect(): void {
    super.connect()
    this.send("enter")
  }

  disconnect(): void {
    this.send("leave")
    super.disconnect()
  }
}

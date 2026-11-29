import { BridgeComponent, type BridgeMessage } from "@hotwired/hotwire-native-bridge"

import { pushGrant, type PushGrant } from "../../lib/native_bridge"

export default class extends BridgeComponent {
  static component = "push-permission"
  static targets = ["button", "status"]
  static values = { url: String, granted: String, denied: String, failed: String, askOnce: Boolean }

  declare readonly hasButtonTarget: boolean
  declare readonly buttonTarget: HTMLButtonElement
  declare readonly statusTarget: HTMLElement
  declare readonly urlValue: string
  declare readonly grantedValue: string
  declare readonly deniedValue: string
  declare readonly failedValue: string
  declare readonly askOnceValue: boolean

  connect(): void {
    super.connect()
    if (this.askOnceValue) this.ask({ once: true })
    else this.element.hidden = false
  }

  request(): void {
    this.buttonTarget.disabled = true
    this.statusTarget.textContent = ""
    this.ask({})
  }

  private ask(data: { once?: boolean }): void {
    this.send("request", data, (message: BridgeMessage) => this.register(pushGrant(message.data)))
  }

  private async register(grant: PushGrant | null): Promise<void> {
    if (!grant) return this.finish(this.deniedValue)

    const response = await fetch(this.urlValue, {
      method: "POST",
      headers: this.headers(),
      body: new URLSearchParams(grant),
    }).catch(() => null)
    this.finish(response?.ok ? this.grantedValue : this.failedValue)
  }

  private finish(message: string): void {
    if (!this.hasButtonTarget) return
    this.buttonTarget.disabled = false
    this.statusTarget.textContent = message
  }

  private headers(): Record<string, string> {
    const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content
    return token ? { "X-CSRF-Token": token } : {}
  }
}

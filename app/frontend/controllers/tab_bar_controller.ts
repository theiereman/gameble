import { Controller } from "@hotwired/stimulus"
import { onGameble } from "../lib/events"

export default class extends Controller<HTMLElement> {
  private stopListening?: () => void

  connect(): void {
    this.stopListening = onGameble("gameble:booster-tab-requested", ({ answer }) => {
      answer(this.element.querySelector<HTMLElement>("a.tab-bar__tab[href*='/booster']"))
    })
  }

  disconnect(): void {
    this.stopListening?.()
    this.stopListening = undefined
  }
}

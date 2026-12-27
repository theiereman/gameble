import { Controller } from "@hotwired/stimulus"
import { onGameble } from "../lib/events"

export default class extends Controller<HTMLElement> {
  private stopListening: Array<() => void> = []

  connect(): void {
    this.stopListening = [
      onGameble("gameble:home-link-requested", ({ answer }) => {
        answer(this.element.querySelector<HTMLElement>(".top-bar__home"))
      }),
    ]
  }

  disconnect(): void {
    for (const stop of this.stopListening) stop()
    this.stopListening = []
  }
}

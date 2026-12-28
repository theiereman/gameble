import { Controller } from "@hotwired/stimulus"
import { onGameble } from "../lib/events"
import { recordCurrentScreen, sessionTrailStorage } from "../lib/history_trail"
import "../lib/turbo"

export default class extends Controller<HTMLElement> {
  private stopListening: Array<() => void> = []

  connect(): void {
    this.stopListening = [
      onGameble("gameble:home-link-requested", ({ answer }) => {
        answer(this.element.querySelector<HTMLElement>(".top-bar__home"))
      }),
      onGameble("gameble:screen-replaced", ({ bar }) => {
        window.Turbo.morphElements(this.element, bar)
        recordCurrentScreen(sessionTrailStorage())
      }),
    ]
  }

  disconnect(): void {
    for (const stop of this.stopListening) stop()
    this.stopListening = []
  }
}

import { Controller } from "@hotwired/stimulus"
import { focusCurrent, switchGroup } from "../lib/frame_focus"

export default class extends Controller<HTMLElement> {
  private group: string | null = null

  remember(event: Event): void {
    this.group = switchGroup(event.target instanceof Element ? event.target : null, this.element.id)
  }

  restore(event: Event): void {
    if (event.target !== this.element || this.group === null) return

    focusCurrent(this.element, this.group)
    this.group = null
  }
}

import { Controller } from "@hotwired/stimulus"

export default class extends Controller<HTMLElement> {
  static targets = ["button"]

  declare readonly buttonTarget: HTMLButtonElement

  turn(): void {
    const flipped = this.element.toggleAttribute("data-flipped")
    this.buttonTarget.setAttribute("aria-pressed", String(flipped))
    for (const face of this.element.querySelectorAll<HTMLElement>(".card-link")) face.inert = flipped
  }
}

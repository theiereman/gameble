import { Controller } from "@hotwired/stimulus"

export default class extends Controller<HTMLAnchorElement> {
  connect(): void {
    this.element.click()
    this.element.remove()
  }
}

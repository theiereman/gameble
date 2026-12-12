import { Controller } from "@hotwired/stimulus"

export default class extends Controller<HTMLElement> {
  pick(event: Event & { params: { friend: string } }): void {
    const live = document.querySelector<HTMLInputElement>('#challenge-friend-sheet input[name="mode"][value="live"]')
    const friend = document.getElementById(`challenge-friend-${event.params.friend}`)
    if (live) {
      live.checked = true
      live.dispatchEvent(new Event("change", { bubbles: true }))
    }
    if (friend instanceof HTMLInputElement) friend.checked = true
  }
}

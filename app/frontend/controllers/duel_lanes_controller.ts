import { Controller } from "@hotwired/stimulus"
import { laneCardPlaces } from "../lib/duel_lanes"

export default class extends Controller<HTMLElement> {
  static targets = ["side"]

  declare readonly sideTargets: HTMLElement[]

  connect(): void {
    for (const side of this.sideTargets) this.place(Array.from(side.children) as HTMLElement[])
  }

  private place(cards: HTMLElement[]): void {
    laneCardPlaces(cards.length).forEach(({ rank, count }, index) => {
      cards[index].style.setProperty("--lane-card-rank", String(rank))
      cards[index].style.setProperty("--lane-card-count", String(count))
    })
  }
}

import { Controller } from "@hotwired/stimulus"
import type { Shot, Step } from "../lib/duel"
import { playSteps } from "../lib/duel_motion"

export default class extends Controller<HTMLElement> {
  play(shot: Shot, steps: readonly Step[]): Promise<void> {
    const board = this.element.closest<HTMLElement>(".duel-table")
    return board ? playSteps(board, this.element, shot, steps) : Promise.resolve()
  }
}

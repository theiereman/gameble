import { Controller } from "@hotwired/stimulus"
import { confirmedIn } from "../lib/confirm_dialog"
import { askEndTurn, endTurnIsAsked } from "../lib/end_turn_prompt"

// Asks before a turn ends with cards still playable, until the player silences it; the duel's menu brings it back.
export default class extends Controller<HTMLElement> {
  static targets = ["dialog", "silence", "setting"]

  declare readonly dialogTarget: HTMLDialogElement
  declare readonly silenceTarget: HTMLInputElement
  declare readonly settingTarget: HTMLInputElement

  connect(): void {
    this.settingTarget.checked = endTurnIsAsked()
  }

  async allows(): Promise<boolean> {
    if (!endTurnIsAsked()) return true
    this.silenceTarget.checked = false
    const confirmed = await confirmedIn(this.dialogTarget)
    if (this.dialogTarget.returnValue && this.silenceTarget.checked) this.remember(false)
    return confirmed
  }

  withdraw(): void {
    if (this.dialogTarget.open) this.dialogTarget.close()
  }

  choose(): void {
    this.remember(this.settingTarget.checked)
  }

  private remember(asked: boolean): void {
    askEndTurn(asked)
    this.settingTarget.checked = asked
  }
}

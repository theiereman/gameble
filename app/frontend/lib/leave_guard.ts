import { holdBack, releaseBack } from "./back_hold"
import { askConfirmation } from "./confirm_dialog"

// Asks before a page with unsaved changes is left: closing or reloading the tab, a Turbo visit, or the browser's Back.
export class LeaveGuard {
  private leaving = false
  private backStop = false

  constructor(
    private readonly unsaved: () => boolean,
    private readonly message: () => string,
  ) {}

  connect(): void {
    window.addEventListener("beforeunload", this.warnUnload)
    document.addEventListener("turbo:before-visit", this.warnVisit)
    holdBack(this.warnBack)
  }

  disconnect(): void {
    window.removeEventListener("beforeunload", this.warnUnload)
    document.removeEventListener("turbo:before-visit", this.warnVisit)
    releaseBack(this.warnBack)
  }

  release(): void {
    this.leaving = true
  }

  pending(): boolean {
    return !this.leaving && this.unsaved()
  }

  // shortcut: the stop stays in the history once the page is left by Save or a link, so Back later shows this page twice.
  changed(): void {
    if (this.backStop || !this.pending()) return
    history.pushState(history.state, "")
    this.backStop = true
  }

  private warnUnload = (event: BeforeUnloadEvent): void => {
    if (!this.pending()) return
    event.preventDefault()
    event.returnValue = ""
  }

  private warnVisit = (event: Event): void => {
    if (!this.pending()) return
    event.preventDefault()
    const { url } = (event as CustomEvent<{ url: string }>).detail
    void askConfirmation(this.message()).then((leave) => {
      if (!leave) return
      this.leaving = true
      window.Turbo.visit(url)
    })
  }

  // Back first lands on the stop pushed at the first change; the stop goes back up while the player answers.
  private warnBack = (): boolean => {
    if (!this.backStop) return false
    this.backStop = false
    if (!this.pending()) {
      this.leaving = true
      history.back()
      return true
    }
    this.changed()
    void askConfirmation(this.message()).then((leave) => {
      if (!leave) return
      this.leaving = true
      this.backStop = false
      history.go(-2)
    })
    return true
  }
}

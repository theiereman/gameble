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
    window.addEventListener("popstate", this.warnBack, true)
  }

  disconnect(): void {
    window.removeEventListener("beforeunload", this.warnUnload)
    document.removeEventListener("turbo:before-visit", this.warnVisit)
    window.removeEventListener("popstate", this.warnBack, true)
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
    if (window.confirm(this.message())) this.leaving = true
    else event.preventDefault()
  }

  // Back first lands on the stop pushed at the first change; a capturing listener runs before Turbo's own.
  private warnBack = (event: PopStateEvent): void => {
    if (!this.backStop) return
    this.backStop = false
    event.stopImmediatePropagation()
    if (this.pending() && !window.confirm(this.message())) {
      this.changed()
      return
    }
    this.leaving = true
    history.back()
  }
}

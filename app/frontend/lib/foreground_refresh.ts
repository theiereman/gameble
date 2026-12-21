import { onGameble } from "./events"
import { holdingUnsavedState } from "./refresh_guard"
import type { TurboGlobal } from "./turbo"

export const FOREGROUND_REFRESH_OFF = "[data-foreground-refresh=off]"
export const STALE_AFTER_MS = 20_000
export const RECONNECTED_STALE_AFTER_MS = 5_000

type Clock = () => number
type TurboForRefresh = Pick<TurboGlobal, "session" | "navigator">

export class ForegroundRefresh {
  private freshAt: number

  constructor(
    private readonly turbo: TurboForRefresh,
    private readonly doc: Document,
    private readonly now: Clock = () => Date.now(),
  ) {
    this.freshAt = now()
  }

  loaded(): void {
    this.freshAt = this.now()
  }

  resumed(): boolean {
    return this.refreshIfOlderThan(STALE_AFTER_MS)
  }

  reconnected(): boolean {
    return this.refreshIfOlderThan(RECONNECTED_STALE_AFTER_MS)
  }

  private refreshIfOlderThan(age: number): boolean {
    if (this.doc.hidden || this.now() - this.freshAt < age || this.blocked()) return false

    this.freshAt = this.now()
    this.turbo.session.refresh(this.doc.baseURI, { method: "morph", scroll: "preserve" })
    return true
  }

  private blocked(): boolean {
    return (
      this.turbo.navigator.currentVisit !== undefined ||
      this.doc.querySelector(FOREGROUND_REFRESH_OFF) !== null ||
      holdingUnsavedState(this.doc.body, this.doc)
    )
  }
}

export function refreshScreenWhenItComesBack(turbo: TurboForRefresh, doc: Document = document): void {
  const refresh = new ForegroundRefresh(turbo, doc)
  doc.addEventListener("turbo:load", () => refresh.loaded())
  doc.addEventListener("visibilitychange", () => refresh.resumed())
  window.addEventListener("pageshow", () => refresh.resumed())
  window.addEventListener("online", () => refresh.reconnected())
  onGameble("gameble:screen-shown", () => refresh.resumed())
}

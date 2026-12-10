import { Controller } from "@hotwired/stimulus"
import { secondsLeft, secondsText } from "../lib/duel_lanes_countdown"

const REPAINT_MS = 250

// Outlives the board's replacements: it holds the player's own lost connection and counts both connection lines down.
export default class extends Controller<HTMLElement> {
  static targets = ["own", "friend"]

  declare readonly ownTarget: HTMLElement
  declare readonly hasOwnTarget: boolean
  declare readonly friendTargets: HTMLElement[]

  private observer: MutationObserver | null = null
  private offline = false
  private dropped = false
  private lostAt: number | null = null
  private timer = 0
  private readonly friendDeadlines = new WeakMap<Element, number>()

  connect(): void {
    this.offline = !navigator.onLine
    this.watchStream()
    this.update()
  }

  disconnect(): void {
    this.observer?.disconnect()
    window.clearTimeout(this.timer)
  }

  ownTargetConnected(): void {
    this.paint()
  }

  friendTargetConnected(line: HTMLElement): void {
    this.friendDeadlines.set(line, performance.now() + Number(line.dataset.seconds) * 1000)
    this.paint()
  }

  goOffline(): void {
    this.offline = true
    this.update()
  }

  goOnline(): void {
    this.offline = false
    this.update()
  }

  private watchStream(): void {
    const stream = this.element.querySelector("turbo-cable-stream-source")
    if (!stream) return
    let reached = stream.hasAttribute("connected")
    this.observer = new MutationObserver(() => {
      if (!stream.isConnected) return
      const connected = stream.hasAttribute("connected")
      reached ||= connected
      this.dropped = reached && !connected
      this.update()
    })
    this.observer.observe(stream, { attributeFilter: ["connected"] })
  }

  private update(): void {
    const lost = this.offline || this.dropped
    if (lost && this.lostAt === null && this.hasOwnTarget) {
      this.lostAt = performance.now()
      this.dispatch("lost", { target: window })
    } else if (!lost && this.lostAt !== null) {
      this.lostAt = null
      // The pushes sent meanwhile are gone: only a fresh page has them.
      window.Turbo.visit(window.location.href, { action: "replace" })
    }
    this.paint()
  }

  private paint(): void {
    window.clearTimeout(this.timer)
    const now = performance.now()
    let counting = false
    const count = (line: HTMLElement, deadline: number) => {
      const left = secondsLeft(deadline, now)
      line.querySelector(".lanes-score__left")!.textContent = secondsText(line.dataset.format!, left)
      counting ||= left > 0
    }
    if (this.hasOwnTarget) {
      this.ownTarget.hidden = this.lostAt === null
      if (this.lostAt !== null) count(this.ownTarget, this.lostAt + Number(this.ownTarget.dataset.seconds) * 1000)
    }
    for (const line of this.friendTargets) {
      line.hidden = this.lostAt !== null
      count(line, this.friendDeadlines.get(line) ?? now)
    }
    if (counting) this.timer = window.setTimeout(() => this.paint(), REPAINT_MS)
  }
}

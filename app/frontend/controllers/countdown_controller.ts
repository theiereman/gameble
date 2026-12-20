import { Controller } from "@hotwired/stimulus"
import "../lib/turbo"
import { formatClock, formatDailyClock } from "../lib/booster_clock"
import { atZero, fetchChip } from "../lib/countdown"
import { onGameble } from "../lib/events"
import { litSegments } from "../lib/gauge"

const RETRY_MS = 5000
const BUSY_RETRY_MS = 250

export default class extends Controller<HTMLElement> {
  static values = {
    seconds: Number,
    refresh: { type: Boolean, default: true },
    refreshUrl: String,
    hours: Boolean,
    total: Number,
    draining: Boolean,
    bare: Boolean,
  }
  static targets = ["clock", "segment"]

  declare readonly secondsValue: number
  declare readonly refreshValue: boolean
  declare readonly refreshUrlValue: string
  declare readonly hoursValue: boolean
  declare readonly totalValue: number
  declare readonly drainingValue: boolean
  declare readonly bareValue: boolean
  declare readonly clockTargets: HTMLElement[]
  declare readonly segmentTargets: HTMLElement[]

  private deadline?: number
  private seconds?: number
  private timer?: number
  private submitting = false
  private gone = false
  private stopListening?: () => void

  private readonly submitStarted = (): void => {
    this.submitting = true
  }

  private readonly submitEnded = (event: Event): void => {
    const { success, fetchResponse } =
      (event as CustomEvent<{ success: boolean; fetchResponse?: { header(name: string): string | null } }>).detail ?? {}
    const stream = fetchResponse?.header("Content-Type")?.startsWith("text/vnd.turbo-stream.html") ?? false
    if (!success || stream) this.submitting = false
  }

  // A timer is frozen while the screen is away: the clock catches up with the deadline when it comes back.
  private readonly resumed = (): void => {
    if (!document.hidden && this.timer !== undefined) this.tick()
  }

  private readonly loaded = (): void => {
    this.submitting = false
  }

  secondsValueChanged(): void {
    if (this.seconds === this.secondsValue && this.deadline !== undefined) return
    this.seconds = this.secondsValue
    this.deadline = performance.now() + this.secondsValue * 1000
    if (this.timer !== undefined) this.tick()
  }

  connect(): void {
    this.gone = false
    document.addEventListener("turbo:submit-start", this.submitStarted)
    document.addEventListener("turbo:submit-end", this.submitEnded)
    document.addEventListener("turbo:load", this.loaded)
    document.addEventListener("visibilitychange", this.resumed)
    this.stopListening = onGameble("gameble:screen-shown", this.resumed)
    this.secondsValueChanged()
    this.tick()
  }

  disconnect(): void {
    this.gone = true
    document.removeEventListener("turbo:submit-start", this.submitStarted)
    document.removeEventListener("turbo:submit-end", this.submitEnded)
    document.removeEventListener("turbo:load", this.loaded)
    document.removeEventListener("visibilitychange", this.resumed)
    this.stopListening?.()
    this.stopListening = undefined
    window.clearTimeout(this.timer)
    this.timer = undefined
  }

  private tick(): void {
    window.clearTimeout(this.timer)
    this.timer = undefined
    const left = (this.deadline ?? 0) - performance.now()
    if (left <= -1000) {
      switch (
        atZero({ submitting: this.submitting, refreshPage: this.refreshValue, refreshUrl: this.refreshUrlValue })
      ) {
        case "wait":
          this.schedule(BUSY_RETRY_MS)
          break
        case "visit":
          window.Turbo.visit(location.href, { action: "replace" })
          this.schedule(RETRY_MS)
          break
        case "fetchChip":
          void this.refreshChip()
          break
        case "stop":
          this.show(0)
      }
      return
    }

    const seconds = Math.max(0, Math.ceil(left / 1000))
    this.show(seconds)
    this.schedule(left > 0 ? left - (seconds - 1) * 1000 : left + 1000)
  }

  private async refreshChip(): Promise<void> {
    const refresh = await fetchChip(this.refreshUrlValue)
    if (this.gone) return
    if (refresh.kind === "render") window.Turbo.renderStreamMessage(refresh.html)
    else if (refresh.kind === "retry") this.schedule(RETRY_MS)
    else this.show(0)
  }

  private show(seconds: number): void {
    const format = this.hoursValue ? formatDailyClock : formatClock
    const clock = this.bareValue ? String(seconds) : format(seconds)
    this.clockTargets.forEach((target) => (target.textContent = clock))
    const shown = this.drainingValue ? seconds : this.totalValue - seconds
    const lit = litSegments(shown, this.totalValue, this.segmentTargets.length)
    this.segmentTargets.forEach((segment, index) => segment.classList.toggle("gauge__segment--lit", index < lit))
  }

  private schedule(wait: number): void {
    this.timer = window.setTimeout(() => this.tick(), Math.max(wait, 16))
  }
}

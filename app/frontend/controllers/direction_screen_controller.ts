import { Controller } from "@hotwired/stimulus"
import "../lib/turbo"
import {
  BREAK_MS,
  JOLT_MS,
  SHOWN_KEY,
  TYPING_MS,
  refreshDelay,
  returnedAfterLongAbsence,
  reveal,
} from "../lib/direction_screen"
import { motionReduced } from "../lib/motion"
import { getItem, setItem } from "../lib/storage"

const FALLBACK_LINE_HEIGHT = 20
const BREAK_GUARD_MS = 5000

export default class extends Controller<HTMLElement> {
  static values = { screen: String, fresh: Boolean }
  static targets = ["text"]

  declare readonly screenValue: string
  declare readonly freshValue: boolean
  declare readonly hasTextTarget: boolean
  declare readonly textTarget: HTMLElement

  private presented = false
  private frame?: number
  private refreshTimer?: number
  private breakTimer?: number
  private joltTimer?: number
  private hiddenAt?: number

  // Turbo's morph would put back the server's classes and drop the typing in progress.
  private readonly keepScreenState = (event: Event): void => {
    const { attributeName } = (event as CustomEvent<{ attributeName: string }>).detail ?? {}
    const own = event.target === this.element || (this.hasTextTarget && event.target === this.textTarget)
    if (own && (attributeName === "class" || attributeName === "style")) event.preventDefault()
  }

  private readonly visibilityChanged = (): void => {
    if (document.hidden) {
      this.hiddenAt = Date.now()
      return
    }
    const hiddenFor = this.hiddenAt === undefined ? 0 : Date.now() - this.hiddenAt
    this.hiddenAt = undefined
    if (returnedAfterLongAbsence(hiddenFor) && !motionReduced() && !this.element.classList.contains("is-breaking"))
      this.thickenInterference()
  }

  screenValueChanged(): void {
    if (!this.hasTextTarget) return
    const changed = this.presented
    this.presented = true
    window.clearTimeout(this.breakTimer)
    this.element.classList.remove("is-breaking")
    this.present(changed)
  }

  connect(): void {
    this.element.addEventListener("turbo:before-morph-attribute", this.keepScreenState)
    document.addEventListener("visibilitychange", this.visibilityChanged)
    this.scheduleWindowChange()
  }

  disconnect(): void {
    this.element.removeEventListener("turbo:before-morph-attribute", this.keepScreenState)
    document.removeEventListener("visibilitychange", this.visibilityChanged)
    this.stopTyping()
    this.element.classList.remove("is-breaking", "is-jolting")
    window.clearTimeout(this.refreshTimer)
    window.clearTimeout(this.breakTimer)
    window.clearTimeout(this.joltTimer)
    this.presented = false
  }

  private present(windowChanged: boolean): void {
    const shownBefore = getItem(SHOWN_KEY) === this.screenValue
    const typed = this.freshValue && (windowChanged || !shownBefore)
    setItem(SHOWN_KEY, this.screenValue)
    if (typed && !motionReduced()) this.startTyping()
    else this.stopTyping()
  }

  private startTyping(): void {
    this.stopTyping()
    const text = this.textTarget
    const lineHeight = parseFloat(getComputedStyle(text).lineHeight) || FALLBACK_LINE_HEIGHT
    const lineCount = Math.max(1, Math.round(text.getBoundingClientRect().height / lineHeight))
    const startedAt = performance.now()
    this.element.classList.add("is-typing")

    const step = (now: number): void => {
      const progress = Math.min((now - startedAt) / TYPING_MS, 1)
      const { lines, fraction } = reveal(progress, lineCount)
      text.style.setProperty("--direction-line", `${lineHeight}px`)
      text.style.setProperty("--direction-done", `${lines * lineHeight}px`)
      text.style.setProperty("--direction-column", String(fraction))
      if (progress < 1) this.frame = window.requestAnimationFrame(step)
      else this.stopTyping()
    }
    step(startedAt)
  }

  private stopTyping(): void {
    if (this.frame !== undefined) window.cancelAnimationFrame(this.frame)
    this.frame = undefined
    this.element.classList.remove("is-typing")
    if (!this.hasTextTarget) return
    for (const name of ["--direction-line", "--direction-done", "--direction-column"])
      this.textTarget.style.removeProperty(name)
  }

  private scheduleWindowChange(): void {
    window.clearTimeout(this.refreshTimer)
    this.refreshTimer = window.setTimeout(this.windowChanged, refreshDelay(Date.now(), Math.random()))
  }

  private readonly windowChanged = (): void => {
    this.scheduleWindowChange()
    if (motionReduced()) {
      this.refresh()
      return
    }
    this.stopTyping()
    this.element.classList.add("is-breaking")
    this.breakTimer = window.setTimeout(() => {
      this.refresh()
      this.breakTimer = window.setTimeout(() => this.element.classList.remove("is-breaking"), BREAK_GUARD_MS)
    }, BREAK_MS)
  }

  private refresh(): void {
    window.Turbo.session.refresh(document.baseURI, { method: "morph", scroll: "preserve" })
  }

  private thickenInterference(): void {
    window.clearTimeout(this.joltTimer)
    this.element.classList.add("is-jolting")
    this.joltTimer = window.setTimeout(() => this.element.classList.remove("is-jolting"), JOLT_MS)
  }
}

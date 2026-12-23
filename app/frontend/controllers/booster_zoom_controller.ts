import { Controller } from "@hotwired/stimulus"
import type { Rarity } from "../lib/card_types"
import { BANNER_TIERS, opensElsewhere } from "../lib/screen"
import { swipeStep } from "../lib/swipe"

export type ZoomView = Readonly<{
  index: number
  tier: Rarity
  title: string
  number: string
  facts: string
  previous: boolean
  next: boolean
}>

type Face = (index: number) => DocumentFragment | null
type Gesture = { id: number; x: number; y: number; tilted: boolean }

export default class BoosterZoomController extends Controller<HTMLDialogElement> {
  static targets = ["previous", "next", "rays", "face", "title", "number", "facts"]

  declare readonly previousTarget: HTMLButtonElement
  declare readonly nextTarget: HTMLButtonElement
  declare readonly raysTarget: HTMLElement
  declare readonly faceTarget: HTMLElement
  declare readonly titleTarget: HTMLElement
  declare readonly numberTarget: HTMLElement
  declare readonly factsTarget: HTMLElement

  private shown: ZoomView | null = null
  private quiet = false
  private gesture: Gesture | null = null

  disconnect(): void {
    this.hide()
  }

  render(view: ZoomView | null, face: Face): void {
    if (view === null) {
      this.hide()
      return
    }
    const before = this.shown
    const opening = before === null
    if (opening || before?.index !== view.index) this.fill(view, face)
    this.previousTarget.disabled = !view.previous
    this.nextTarget.disabled = !view.next
    this.shown = view

    if (opening) {
      if (typeof this.element.showModal === "function" && !this.element.open) this.element.showModal()
      this.titleTarget.focus()
    } else if (before?.previous !== view.previous || before?.next !== view.next) {
      this.keepFocusInside()
    }
  }

  previous(): void {
    this.dispatch("step", { detail: { step: -1 } })
  }

  next(): void {
    this.dispatch("step", { detail: { step: 1 } })
  }

  leave(event: MouseEvent): void {
    const link = event.target instanceof Element ? event.target.closest("a[href]:not([target=_blank])") : null
    if (link && !opensElsewhere(event)) this.dispatch("leave")
  }

  factsArrived(event: Event): void {
    if (event.target === this.factsTarget) this.factsTarget.inert = false
  }

  factsMissing(event: Event): void {
    event.preventDefault()
    this.factsTarget.replaceChildren()
  }

  scrim(event: MouseEvent): void {
    if (event.target === this.element) this.shut()
  }

  shut(): void {
    if (this.element.open) this.element.close()
  }

  closed(): void {
    this.shown = null
    if (this.quiet) {
      this.quiet = false
      return
    }
    this.dispatch("close")
  }

  press(event: PointerEvent): void {
    if (event.pointerType !== "touch" || !event.isPrimary) return
    this.gesture = { id: event.pointerId, x: event.clientX, y: event.clientY, tilted: false }
  }

  drag(event: PointerEvent): void {
    const gesture = this.gesture
    if (gesture && gesture.id === event.pointerId && (event.currentTarget as Element).querySelector("[data-tilting]"))
      gesture.tilted = true
  }

  release(event: PointerEvent): void {
    const gesture = this.gesture
    this.gesture = null
    if (!gesture || gesture.id !== event.pointerId || gesture.tilted || !this.shown) return
    const step = swipeStep(event.clientX - gesture.x, event.clientY - gesture.y)
    if (step !== 0 && (step > 0 ? this.shown.next : this.shown.previous)) this.dispatch("step", { detail: { step } })
  }

  cancel(): void {
    this.gesture = null
  }

  private hide(): void {
    this.shown = null
    if (!this.element.open) return
    this.quiet = true
    this.element.close()
  }

  private fill({ index, tier, title, number, facts }: ZoomView, face: Face): void {
    const rays = BANNER_TIERS.includes(tier)
    this.raysTarget.hidden = !rays
    this.raysTarget.className = rays
      ? `card-rays card-rays--${tier} booster-zoom__rays`
      : "card-rays booster-zoom__rays"
    this.faceTarget.replaceChildren(face(index) ?? "")
    this.titleTarget.textContent = title
    this.numberTarget.textContent = number
    this.factsTarget.inert = true
    this.factsTarget.setAttribute("src", facts)
  }

  private keepFocusInside(): void {
    const focused = document.activeElement
    if (!this.element.open) return
    if (!this.element.contains(focused) || (focused instanceof HTMLButtonElement && focused.disabled))
      this.titleTarget.focus()
  }
}

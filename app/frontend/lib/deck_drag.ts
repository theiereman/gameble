import { dispatchGameble } from "./events"
import { TOUCH_HOLD_MS, pastThreshold } from "./showcase_order"

export type DragHost = {
  targetAt(x: number, y: number): number | null
  lift(button: HTMLElement): HTMLElement | null
  over(button: HTMLElement, index: number | null): void
  drop(button: HTMLElement, index: number | null): void
  end(button: HTMLElement): void
}

type Gesture = {
  button: HTMLElement
  pointerId: number
  touch: boolean
  startX: number
  startY: number
  holdTimer?: number
  ghost?: HTMLElement
  grabX: number
  grabY: number
  over: number | null
}

export class DeckDrag {
  private gesture?: Gesture
  private swallow = false

  constructor(
    private readonly root: HTMLElement,
    private readonly host: DragHost,
  ) {}

  connect(): void {
    this.root.addEventListener("touchmove", this.holdScroll, { passive: false })
    this.root.addEventListener("contextmenu", this.stopMenu)
  }

  disconnect(): void {
    this.root.removeEventListener("touchmove", this.holdScroll)
    this.root.removeEventListener("contextmenu", this.stopMenu)
    this.cancel()
  }

  consumeClick(): boolean {
    const swallowed = this.swallow
    this.swallow = false
    return swallowed
  }

  press(event: PointerEvent): void {
    if (this.gesture || !event.isPrimary || event.button !== 0) return
    const button = event.currentTarget as HTMLElement
    this.gesture = {
      button,
      pointerId: event.pointerId,
      touch: event.pointerType === "touch",
      startX: event.clientX,
      startY: event.clientY,
      grabX: 0,
      grabY: 0,
      over: null,
    }
    if (this.gesture.touch) this.gesture.holdTimer = window.setTimeout(() => this.lift(), TOUCH_HOLD_MS)
    window.addEventListener("pointermove", this.follow)
    window.addEventListener("pointerup", this.release)
    window.addEventListener("pointercancel", this.pointerCancelled)
    window.addEventListener("keydown", this.escape)
  }

  private follow = (event: PointerEvent): void => {
    const gesture = this.gesture
    if (!gesture || event.pointerId !== gesture.pointerId) return
    if (!gesture.ghost) {
      if (!pastThreshold(event.clientX - gesture.startX, event.clientY - gesture.startY)) return
      if (gesture.touch) return this.cancel()
      this.lift()
    }
    if (!this.gesture?.ghost) return
    event.preventDefault()
    this.carry(event.clientX, event.clientY)
  }

  private lift(): void {
    const gesture = this.gesture
    if (!gesture || gesture.ghost) return
    window.clearTimeout(gesture.holdTimer)
    const face = this.host.lift(gesture.button)
    if (!face) return this.cancel()

    const box = face.getBoundingClientRect()
    const ghost = face.cloneNode(true) as HTMLElement
    ghost.classList.add("deck-ghost")
    ghost.style.width = `${box.width}px`
    this.root.append(ghost)
    gesture.ghost = ghost
    gesture.grabX = gesture.startX - box.left
    gesture.grabY = gesture.startY - box.top
    if (gesture.touch) {
      navigator.vibrate?.(12)
      dispatchGameble("gameble:touch-held", { held: true })
    }
  }

  private carry(x: number, y: number): void {
    const gesture = this.gesture
    if (!gesture?.ghost) return
    gesture.ghost.style.translate = `${x - gesture.grabX}px ${y - gesture.grabY}px`
    const index = this.host.targetAt(x, y)
    if (index !== gesture.over) {
      gesture.over = index
      this.host.over(gesture.button, index)
    }
  }

  private release = (event: PointerEvent): void => {
    const gesture = this.gesture
    if (!gesture || event.pointerId !== gesture.pointerId) return
    const dragged = gesture.ghost !== undefined
    this.finish()
    if (!dragged) return

    this.swallow = true
    window.setTimeout(() => (this.swallow = false), 0)
    this.host.drop(gesture.button, this.host.targetAt(event.clientX, event.clientY))
    this.host.end(gesture.button)
  }

  private pointerCancelled = (event: PointerEvent): void => {
    if (event.pointerId === this.gesture?.pointerId) this.cancel()
  }

  private escape = (event: KeyboardEvent): void => {
    if (event.key !== "Escape" || !this.gesture?.ghost) return
    event.preventDefault()
    this.cancel()
  }

  private cancel(): void {
    const gesture = this.gesture
    if (!gesture) return
    const dragged = gesture.ghost !== undefined
    this.finish()
    if (dragged) this.host.end(gesture.button)
  }

  private finish(): void {
    const gesture = this.gesture
    if (!gesture) return
    this.gesture = undefined
    window.clearTimeout(gesture.holdTimer)
    gesture.ghost?.remove()
    if (gesture.ghost && gesture.touch) dispatchGameble("gameble:touch-held", { held: false })
    window.removeEventListener("pointermove", this.follow)
    window.removeEventListener("pointerup", this.release)
    window.removeEventListener("pointercancel", this.pointerCancelled)
    window.removeEventListener("keydown", this.escape)
  }

  private holdScroll = (event: TouchEvent): void => {
    if (this.gesture?.ghost && event.cancelable) event.preventDefault()
  }

  private stopMenu = (event: Event): void => {
    if (this.gesture?.touch) event.preventDefault()
  }
}

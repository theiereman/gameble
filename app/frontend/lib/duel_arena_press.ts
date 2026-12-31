import { travelled, type Point } from "./duel_arena_drag"

export const PRESS_MS = 450

// iOS WebKit fires no contextmenu on a touch long press.
export class LongPress {
  held = false
  private timer = 0
  private readonly abort = new AbortController()

  constructor(
    event: PointerEvent,
    private readonly open: () => void,
  ) {
    if (event.pointerType === "mouse") this.abort.abort()
    else this.watch(event)
  }

  private watch(event: PointerEvent): void {
    const start: Point = { x: event.clientX, y: event.clientY }
    const options = { signal: this.abort.signal }
    window.addEventListener(
      "pointermove",
      (moved) => travelled(start, { x: moved.clientX, y: moved.clientY }) && this.cancel(),
      options,
    )
    window.addEventListener("pointerup", () => this.cancel(), options)
    window.addEventListener("pointercancel", () => this.cancel(), options)
    this.timer = window.setTimeout(() => {
      this.hold()
      this.open()
    }, PRESS_MS)
  }

  hold(): void {
    if (this.abort.signal.aborted) return
    this.held = true
    this.cancel()
  }

  cancel(): void {
    window.clearTimeout(this.timer)
    this.abort.abort()
  }
}

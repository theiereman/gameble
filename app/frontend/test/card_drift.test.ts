import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { attachDrift } from "../lib/card_art/drift"
import { serverTemplate } from "../lib/server_html"

let frames: FrameRequestCallback[]
let detach: () => void
const onLean = vi.fn()

const runFrames = (most = 500) => {
  for (let count = 0; count < most && frames.length > 0; count++) frames.splice(0).forEach((frame) => frame(0))
}

const point = (type: string, x: number, y: number, pointerType = "mouse", target: EventTarget = document.body) => {
  const event = new PointerEvent(type, { clientX: x, clientY: y, pointerType, bubbles: true, cancelable: true })
  target.dispatchEvent(event)
  return event
}

const lastLean = () => onLean.mock.lastCall?.[0]

describe("attachDrift", () => {
  beforeEach(() => {
    frames = []
    onLean.mockClear()
    vi.stubGlobal("requestAnimationFrame", (frame: FrameRequestCallback) => frames.push(frame))
    vi.stubGlobal("cancelAnimationFrame", () => frames.splice(0))
    document.body.replaceChildren(
      serverTemplate(`<div id="card"></div><button></button><dialog><p></p></dialog>`).content,
    )
    const card = document.querySelector<HTMLElement>("#card")!
    vi.spyOn(card, "getBoundingClientRect").mockReturnValue(new DOMRect(100, 100, 100, 200))
    detach = attachDrift(card, onLean)
  })

  afterEach(() => {
    detach()
    delete document.documentElement.dataset.motion
    vi.unstubAllGlobals()
  })

  it("eases to the pointer, even through a button covering the card, and back to level once it leaves", () => {
    point("pointermove", 200, 200, "mouse", document.querySelector("button")!)
    runFrames(2)
    expect(lastLean().dx).toBeGreaterThan(0)
    expect(lastLean().dx).toBeLessThan(0.5)
    runFrames()
    expect(lastLean()).toEqual({ dx: 0.5, dy: 0 })

    point("pointermove", 10, 10)
    runFrames()
    expect(lastLean()).toEqual({ dx: 0, dy: 0 })
  })

  it.each(["pointerup", "pointercancel"])("follows a finger without keeping its gesture, until %s", (end) => {
    expect(point("pointerdown", 200, 200, "touch").defaultPrevented).toBe(false)
    runFrames()
    expect(lastLean()).toEqual({ dx: 0.5, dy: 0 })

    point(end, 200, 200, "touch")
    runFrames()
    expect(lastLean()).toEqual({ dx: 0, dy: 0 })
  })

  it("stays level away from the pointer, under a dialog, with reduced motion and once detached", () => {
    point("pointermove", 10, 10)
    runFrames()
    point("pointermove", 200, 200, "mouse", document.querySelector("dialog p")!)
    runFrames()
    document.documentElement.dataset.motion = "reduced"
    point("pointermove", 200, 200)
    runFrames()
    delete document.documentElement.dataset.motion
    detach()
    point("pointermove", 200, 200)
    runFrames()

    expect(onLean).not.toHaveBeenCalled()
  })

  it("handles the pointer once a frame", () => {
    for (let x = 110; x < 190; x++) point("pointermove", x, 200)
    expect(frames).toHaveLength(1)
  })
})

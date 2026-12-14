// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from "vitest"
import { holdFrameHeightWhileRendering } from "./frame_height_hold"

const frameOfHeight = (height: number, attributes: Record<string, string> = {}) => {
  const frame = document.createElement("turbo-frame")
  Object.entries(attributes).forEach(([name, value]) => frame.setAttribute(name, value))
  frame.getBoundingClientRect = () => ({ height }) as DOMRect
  document.body.append(frame)
  return frame
}

const render = (frame: HTMLElement) => {
  frame.dispatchEvent(new Event("turbo:before-frame-render", { bubbles: true }))
  return () => frame.dispatchEvent(new Event("turbo:frame-render", { bubbles: true }))
}

describe("holdFrameHeightWhileRendering", () => {
  holdFrameHeightWhileRendering()

  afterEach(() => {
    document.body.replaceChildren()
    vi.useRealTimers()
  })

  it("keeps a frame at its height while its new content renders, then lets it go on the next frame", () => {
    vi.useFakeTimers()
    const frame = frameOfHeight(1532)

    const rendered = render(frame)
    expect(frame.style.minHeight).toBe("1532px")

    rendered()
    expect(frame.style.minHeight).toBe("1532px")
    vi.runAllTimers()
    expect(frame.style.minHeight).toBe("")
  })

  it("leaves a frame that brings itself into view alone", () => {
    const frame = frameOfHeight(800, { autoscroll: "" })

    render(frame)

    expect(frame.style.minHeight).toBe("")
  })
})

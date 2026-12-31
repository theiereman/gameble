import { describe, expect, it } from "vitest"
import { placeBubble, type Box } from "./bubble_place"

const frame = { left: 0, top: 0, width: 400, height: 200 }
const bubble = { width: 100, height: 40 }
const box = (left: number, top: number, width = 40, height = 40): Box => ({ left, top, width, height })

const touches = (one: Box, other: Box) =>
  one.left < other.left + other.width &&
  other.left < one.left + one.width &&
  one.top < other.top + other.height &&
  other.top < one.top + one.height

describe("placing a bubble beside its target", () => {
  it.each([
    ["in the middle", [box(180, 80)]],
    ["against the top", [box(180, 0)]],
    ["in the bottom corner", [box(360, 160)]],
    ["two at once", [box(100, 160), box(180, 80)]],
  ])("stays in the frame and off its targets, %s", (_case, targets) => {
    const at = placeBubble(bubble, targets, frame)

    expect(at.left).toBeGreaterThanOrEqual(0)
    expect(at.top).toBeGreaterThanOrEqual(0)
    expect(at.left + at.width).toBeLessThanOrEqual(frame.width)
    expect(at.top + at.height).toBeLessThanOrEqual(frame.height)
    for (const target of targets) expect(touches(at, target)).toBe(false)
  })

  it("leaves in sight what it was asked to, when another side is free", () => {
    const above = box(150, 20, 100, 50)

    expect(touches(placeBubble(bubble, [box(180, 80)], frame, [above]), above)).toBe(false)
  })
})

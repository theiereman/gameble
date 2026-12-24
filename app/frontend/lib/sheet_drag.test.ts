import { describe, expect, it } from "vitest"
import { DISMISS_DISTANCE, dismisses, dragOffset } from "./sheet_drag"

describe("dragOffset", () => {
  it("follows a finger moving down", () => {
    expect(dragOffset(100, 180)).toBe(80)
  })

  it("never lifts the sheet above its place", () => {
    expect(dragOffset(100, 40)).toBe(0)
    expect(dragOffset(100, 100)).toBe(0)
  })
})

describe("dismisses", () => {
  it("closes a tall sheet from the fixed distance on", () => {
    expect(dismisses(DISMISS_DISTANCE, 600)).toBe(true)
    expect(dismisses(200, 600)).toBe(true)
    expect(dismisses(DISMISS_DISTANCE - 1, 600)).toBe(false)
    expect(dismisses(30, 600)).toBe(false)
  })

  it("closes a short sheet from a third of its height", () => {
    expect(dismisses(40, 120)).toBe(true)
    expect(dismisses(39, 120)).toBe(false)
  })

  it("keeps a sheet that has not moved", () => {
    expect(dismisses(0, 0)).toBe(false)
    expect(dismisses(0, 600)).toBe(false)
  })
})

import { describe, expect, it } from "vitest"
import { tilt, travelled } from "./duel_arena_drag"

describe("a card dragged by the pointer", () => {
  it.each([
    [{ x: 4, y: 3 }, false],
    [{ x: 5, y: 5 }, true],
  ])("starts following the pointer only past a few pixels (%o)", (to, expected) => {
    expect(travelled({ x: 0, y: 0 }, to)).toBe(expected)
  })

  it.each([
    [30, 5],
    [200, 12],
    [-200, -12],
  ])("tilts with the pointer's speed, within bounds (%i px)", (dx, degrees) => {
    expect(tilt(dx)).toBe(degrees)
  })
})

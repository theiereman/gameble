// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import { aimWith, canShoot, choose, EXPOSED, idle, incomingMoveNumber, isAiming, isStale, targetField } from "./duel"

describe("aiming", () => {
  it("starts idle and aims with a hand card", () => {
    expect(isAiming(idle)).toBe(false)
    expect(isAiming(aimWith("2"))).toBe(true)
  })

  it("chooses a target only while aiming, and shoots once both are chosen", () => {
    expect(choose(idle, "1")).toEqual(idle)
    expect(canShoot(aimWith("2"))).toBe(false)
    expect(canShoot(choose(aimWith("2"), "1"))).toBe(true)
  })

  it("switching the shooter drops the target", () => {
    expect(aimWith("3")).toEqual({ card: "3", target: null })
  })

  it("sends no target for an exposed side", () => {
    expect(targetField(EXPOSED)).toBe("")
    expect(targetField("4")).toBe("4")
    expect(targetField(null)).toBe("")
  })
})

describe("stale boards", () => {
  it("drops a board that is not newer than the one shown", () => {
    expect(isStale(5, 4)).toBe(true)
    expect(isStale(5, 5)).toBe(true)
    expect(isStale(5, 6)).toBe(false)
  })

  it("reads the move number of a stream's board", () => {
    const stream = document.createElement("turbo-stream")
    stream.innerHTML = '<template><div id="duel-board" data-duel-move-number-value="7"></div></template>'
    expect(incomingMoveNumber(stream)).toBe(7)
    expect(incomingMoveNumber(document.createElement("turbo-stream"))).toBeNull()
  })
})

import { describe, expect, it } from "vitest"
import { choose, pending, setDuration, setStart, start, type Picked, type WantedTableState } from "./wanted_table"

const auction: Picked = { choice: "auction", start: "900", duration: "24" }

const drawn = (): WantedTableState => start({ a: auction, b: { choice: "entrust", start: "", duration: "24" } })

describe("the choices", () => {
  it("is pending once a choice, a price or a duration moves from the draw", () => {
    const state = drawn()
    expect(pending(state)).toBe(false)
    expect(pending(choose(state, "a", "entrust"))).toBe(true)
    expect(pending(setStart(state, "a", "5"))).toBe(true)
    expect(pending(setDuration(state, "a", "72"))).toBe(true)
    expect(pending(choose(choose(state, "a", "entrust"), "a", "auction"))).toBe(false)
  })

  it("keeps the same state for a change that moves nothing, or for a line it does not know", () => {
    const state = drawn()
    expect(choose(state, "a", "auction")).toBe(state)
    expect(setStart(state, "a", "900")).toBe(state)
    expect(setDuration(state, "gone", "72")).toBe(state)
  })
})

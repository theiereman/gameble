import { describe, expect, it } from "vitest"
import { afterLoad, pressed } from "./grand_inventory"

describe("afterLoad", () => {
  it("announces the new reading after a scope chip and does nothing otherwise", () => {
    expect(afterLoad("scope")).toBe("announce")
    expect(afterLoad(null)).toBe("none")
  })
})

describe("pressed", () => {
  it("presses the chosen chip only", () => {
    expect(pressed(["all", "current", "week"], "week")).toEqual([false, false, true])
  })

  it("presses none for a choice that is not a chip", () => {
    expect(pressed(["all", "current"], "other")).toEqual([false, false])
    expect(pressed(["all", "current"], null)).toEqual([false, false])
  })
})

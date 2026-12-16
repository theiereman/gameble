import { describe, expect, it } from "vitest"
import { counterText, isOver } from "./name_counter"

describe("name counter", () => {
  it("reads the length against the maximum", () => {
    expect(counterText(5, 24)).toBe("5 / 24")
  })

  it("is over only past the maximum", () => {
    expect(isOver(24, 24)).toBe(false)
    expect(isOver(25, 24)).toBe(true)
  })
})

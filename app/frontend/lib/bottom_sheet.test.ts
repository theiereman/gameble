import { describe, expect, it } from "vitest"
import { focusWrapTarget, visitLeavesPage } from "./bottom_sheet"

describe("visitLeavesPage", () => {
  it("is left by a visit that renders a page, kept by one that only follows a frame", () => {
    expect(visitLeavesPage({ willRender: true })).toBe(true)
    expect(visitLeavesPage({ willRender: false })).toBe(false)
  })

  it("counts as left when no visit tells otherwise", () => {
    expect(visitLeavesPage(undefined)).toBe(true)
    expect(visitLeavesPage({})).toBe(true)
  })
})

describe("focusWrapTarget", () => {
  const items = ["close", "first choice", "last choice"]

  it("wraps Tab from the last element to the first", () => {
    expect(focusWrapTarget(items, "last choice", false)).toBe("close")
  })

  it("wraps Shift+Tab from the first element to the last", () => {
    expect(focusWrapTarget(items, "close", true)).toBe("last choice")
  })

  it("leaves the move to the browser between the ends", () => {
    expect(focusWrapTarget(items, "first choice", false)).toBeUndefined()
    expect(focusWrapTarget(items, "first choice", true)).toBeUndefined()
    expect(focusWrapTarget(items, "close", false)).toBeUndefined()
    expect(focusWrapTarget(items, "last choice", true)).toBeUndefined()
  })

  it("brings back a focus found outside", () => {
    expect(focusWrapTarget(items, null, false)).toBe("close")
    expect(focusWrapTarget(items, "elsewhere", true)).toBe("last choice")
  })

  it("has nothing to wrap to in an empty sheet", () => {
    expect(focusWrapTarget([], null, false)).toBeUndefined()
  })
})

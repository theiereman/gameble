import { describe, expect, it } from "vitest"
import { isAtBottom, isSendShortcut } from "./trade_thread"

describe("isAtBottom", () => {
  it("is true at the end of the list and within a few pixels of it", () => {
    expect(isAtBottom({ scrollHeight: 500, scrollTop: 300, clientHeight: 200 })).toBe(true)
    expect(isAtBottom({ scrollHeight: 500, scrollTop: 290, clientHeight: 200 })).toBe(true)
  })

  it("is false once the reader has scrolled up", () => {
    expect(isAtBottom({ scrollHeight: 500, scrollTop: 100, clientHeight: 200 })).toBe(false)
  })
})

describe("isSendShortcut", () => {
  it("sends on Ctrl or Cmd with Enter and adds a line on Enter alone", () => {
    expect(isSendShortcut({ key: "Enter", ctrlKey: true, metaKey: false })).toBe(true)
    expect(isSendShortcut({ key: "Enter", ctrlKey: false, metaKey: true })).toBe(true)
    expect(isSendShortcut({ key: "Enter", ctrlKey: false, metaKey: false })).toBe(false)
    expect(isSendShortcut({ key: "a", ctrlKey: true, metaKey: false })).toBe(false)
  })
})

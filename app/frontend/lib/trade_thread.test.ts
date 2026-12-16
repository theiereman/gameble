import { describe, expect, it } from "vitest"
import { fillTemplate, isAtBottom, isSendShortcut, startsBurst } from "./trade_thread"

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

describe("startsBurst", () => {
  it("opens a burst with the first arrival and again after a quiet spell", () => {
    expect(startsBurst(undefined, 1000)).toBe(true)
    expect(startsBurst(1000, 2000)).toBe(false)
    expect(startsBurst(1000, 7000)).toBe(true)
  })
})

describe("fillTemplate", () => {
  it("puts each named value in its place and leaves an unknown name as written", () => {
    expect(fillTemplate("Messages, %{count}, %{unread} new", { count: 4, unread: 1 })).toBe("Messages, 4, 1 new")
    expect(fillTemplate("%{other}", { count: 1 })).toBe("%{other}")
  })
})

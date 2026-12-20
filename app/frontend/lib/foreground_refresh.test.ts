// @vitest-environment happy-dom
import { beforeEach, describe, expect, it, vi } from "vitest"
import { ForegroundRefresh, RECONNECTED_STALE_AFTER_MS, STALE_AFTER_MS } from "./foreground_refresh"

describe("ForegroundRefresh", () => {
  let time: number
  let currentVisit: unknown
  const refresh = vi.fn()
  const turbo = {
    session: { refresh },
    get navigator() {
      return { currentVisit }
    },
  } as never

  const put = (tag: string, attributes: Record<string, string> = {}): HTMLElement => {
    const element = document.createElement(tag)
    for (const [name, value] of Object.entries(attributes)) element.setAttribute(name, value)
    document.body.replaceChildren(element)
    return element
  }

  const build = (): ForegroundRefresh => new ForegroundRefresh(turbo, document, () => time)

  beforeEach(() => {
    time = 1_000_000
    currentVisit = undefined
    refresh.mockClear()
    put("main")
  })

  it("refreshes in place a screen that has been there too long", () => {
    const screen = build()
    time += STALE_AFTER_MS
    expect(screen.resumed()).toBe(true)
    expect(refresh).toHaveBeenCalledWith(document.baseURI, { method: "morph", scroll: "preserve" })
  })

  it("leaves a recent screen alone and counts a load as fresh", () => {
    const screen = build()
    time += STALE_AFTER_MS - 1
    expect(screen.resumed()).toBe(false)
    time += 10
    screen.loaded()
    time += STALE_AFTER_MS - 1
    expect(screen.resumed()).toBe(false)
    expect(refresh).not.toHaveBeenCalled()
  })

  it("refreshes once, not again until the screen is old again", () => {
    const screen = build()
    time += STALE_AFTER_MS
    screen.resumed()
    expect(screen.resumed()).toBe(false)
    expect(refresh).toHaveBeenCalledTimes(1)
  })

  it("comes back sooner when the network does", () => {
    const screen = build()
    time += RECONNECTED_STALE_AFTER_MS
    expect(screen.resumed()).toBe(false)
    expect(screen.reconnected()).toBe(true)
  })

  it.each([
    ["a visit is under way", () => (currentVisit = {})],
    ["the screen opted out", () => put("main", { "data-foreground-refresh": "off" })],
    ["a dialog is open", () => put("dialog", { open: "" })],
    [
      "text is unsent",
      () => {
        const field = put("input", { type: "text", value: "" }) as HTMLInputElement
        field.value = "draft"
      },
    ],
    ["a hold is set", () => put("div", { "data-live-refresh-hold": "" })],
  ])("waits while %s", (_name, setUp) => {
    const screen = build()
    setUp()
    time += STALE_AFTER_MS
    expect(screen.resumed()).toBe(false)
    expect(refresh).not.toHaveBeenCalled()
  })
})

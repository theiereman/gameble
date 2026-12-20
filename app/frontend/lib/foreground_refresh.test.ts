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

  const build = (): ForegroundRefresh => new ForegroundRefresh(turbo, document, () => time)

  beforeEach(() => {
    time = 1_000_000
    currentVisit = undefined
    refresh.mockClear()
    document.body.innerHTML = "<main><p>screen</p></main>"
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
    ["the screen opted out", () => (document.body.innerHTML = '<main data-foreground-refresh="off"></main>')],
    ["a dialog is open", () => (document.body.innerHTML = "<dialog open></dialog>")],
    [
      "text is unsent",
      () => {
        document.body.innerHTML = '<input type="text" value="">'
        document.querySelector("input")!.value = "draft"
      },
    ],
    ["a hold is set", () => (document.body.innerHTML = "<div data-live-refresh-hold></div>")],
  ])("waits while %s", (_name, setUp) => {
    const screen = build()
    setUp()
    time += STALE_AFTER_MS
    expect(screen.resumed()).toBe(false)
    expect(refresh).not.toHaveBeenCalled()
  })
})

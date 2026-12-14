// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import screen from "../../../test/frontend_fixtures/trades_screen.html?raw"
import { mount } from "../test/mount"
import TradeRowsController from "./trade_rows_controller"

const section = () => document.querySelector<HTMLElement>("section.trades")!
const rows = () => Array.from(document.querySelectorAll<HTMLAnchorElement>("a.trade-row"))
const frame = () => document.getElementById("trade-board-frame")!
const current = () => rows().map((row) => row.getAttribute("aria-current"))
const keepPage = (event: Event) => event.preventDefault()

const click = (row: HTMLAnchorElement, init: MouseEventInit = {}) =>
  row.dispatchEvent(new MouseEvent("click", { bubbles: true, cancelable: true, button: 0, ...init }))

describe("the trades list on the server markup", () => {
  beforeEach(async () => {
    document.addEventListener("click", keepPage)
    await mount(screen, { "trade-rows": TradeRowsController })
  })

  afterEach(() => {
    document.removeEventListener("click", keepPage)
    vi.restoreAllMocks()
  })

  it("on a wide screen loads the row's board into the board's frame and marks the row current", () => {
    click(rows()[1]!)

    expect(rows()[1]!.dataset.turboFrame).toBe("trade-board-frame")
    expect(current()).toEqual([null, "page"])

    click(rows()[0]!)

    expect(current()).toEqual(["page", null])
  })

  it("on a single-column screen sends the row to the whole page and leaves the marks to it", () => {
    vi.spyOn(window, "matchMedia").mockReturnValue({ matches: true } as MediaQueryList)

    click(rows()[1]!)

    expect(rows()[1]!.dataset.turboFrame).toBe("_top")
    expect(current()).toEqual([null, null])
  })

  it("ignores a click with a modifier key or another button, which opens the trade elsewhere", () => {
    click(rows()[1]!, { metaKey: true })
    click(rows()[1]!, { ctrlKey: true })
    click(rows()[1]!, { shiftKey: true })
    click(rows()[1]!, { button: 1 })

    expect(current()).toEqual([null, null])
  })

  it("puts the screen in its board state and names the trade in the title once the board arrives", () => {
    document.querySelector<HTMLElement>("[data-trade-rows-target=title]")!.dataset.title = "Trade with Max"

    frame().dispatchEvent(new Event("turbo:frame-load", { bubbles: true }))

    expect(section().classList).toContain("trades--board")
    expect(section().classList).not.toContain("trades--list")
    expect(document.title).toBe("Trade with Max")
  })

  it("leaves the screen alone when another frame loads", () => {
    const other = document.querySelector<HTMLElement>("turbo-frame:not(#trade-board-frame)") ?? section()
    other.dispatchEvent(new Event("turbo:frame-load", { bubbles: true }))

    expect(section().classList).toContain("trades--list")
  })
})

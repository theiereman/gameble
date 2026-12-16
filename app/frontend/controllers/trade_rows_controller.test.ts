// @vitest-environment happy-dom
import { beforeEach, describe, expect, it } from "vitest"
import screen from "../../../test/frontend_fixtures/trades_screen.html?raw"
import { mount } from "../test/mount"
import TradeRowsController from "./trade_rows_controller"

const section = () => document.querySelector<HTMLElement>("section.trades")!
const frame = () => document.getElementById("trade-board-frame")!

describe("the trades list on the server markup", () => {
  beforeEach(async () => {
    await mount(screen, { "trade-rows": TradeRowsController })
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

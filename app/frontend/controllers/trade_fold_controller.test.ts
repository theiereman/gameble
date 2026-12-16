// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import screen from "../../../test/frontend_fixtures/trades_screen.html?raw"
import { fakeFetch } from "../test/fake_fetch"
import { mount } from "../test/mount"
import BottomSheetController from "./bottom_sheet_controller"
import TradeFoldController from "./trade_fold_controller"
import TradeThreadController from "./trade_thread_controller"

const fold = () => document.querySelector<HTMLButtonElement>("button.trade-fold")!
const panel = () => document.querySelector<HTMLElement>("#trade-thread")!
const stage = () => document.querySelector<HTMLElement>(".trades__stage")!
const sheet = () => document.querySelector<HTMLDialogElement>("dialog#trade-thread-sheet")!
const status = () => document.querySelector<HTMLElement>("[data-trade-fold-target=status]")!
const unread = () => document.querySelector<HTMLElement>("[data-trade-fold-target=unread]")!
const announcements = () => document.querySelector<HTMLElement>("[data-trade-thread-target=announcements]")!

function arrive(notice: string) {
  const line = document.createElement("p")
  line.dataset.notice = notice
  announcements().append(line)
  return Promise.resolve().then(() => Promise.resolve())
}

describe("the fold under the board on the server markup", () => {
  beforeEach(async () => {
    fakeFetch({ "POST /en/trades/TOKEN/messages/read": { status: 204 } })
    HTMLDialogElement.prototype.showModal = function (this: HTMLDialogElement) {
      this.setAttribute("open", "")
    }
    await mount(screen, {
      "trade-fold": TradeFoldController,
      "trade-thread": TradeThreadController,
      "bottom-sheet": BottomSheetController,
    })
    vi.spyOn(panel(), "getClientRects").mockReturnValue([] as unknown as DOMRectList)
  })

  afterEach(() => {
    vi.restoreAllMocks()
  })

  it("counts what arrives while the thread is out of sight, names it, and says it once per burst", async () => {
    await arrive("New message from Lea")
    await arrive("New message from Lea")

    expect(unread().hidden).toBe(false)
    expect(unread().textContent).toContain("2")
    expect(fold().getAttribute("aria-label")).toMatch(/2 new/)
    expect(status().querySelectorAll("p")).toHaveLength(1)
    expect(status().textContent).toBe("New message from Lea")
  })

  it("moves the thread into the sheet when the fold opens it and back when the sheet closes", async () => {
    await arrive("New message from Lea")

    fold().click()

    expect(sheet().open).toBe(true)
    expect(sheet().contains(panel())).toBe(true)
    expect(unread().hidden).toBe(true)
    expect(fold().getAttribute("aria-label")).not.toMatch(/new/)

    sheet().dispatchEvent(new Event("close"))

    expect(stage().contains(panel())).toBe(true)
    expect(sheet().contains(panel())).toBe(false)
  })

  it("counts nothing while the thread is on screen", async () => {
    vi.restoreAllMocks()
    await arrive("New message from Lea")

    expect(unread().hidden).toBe(true)
    expect(status().textContent).toBe("")
  })
})

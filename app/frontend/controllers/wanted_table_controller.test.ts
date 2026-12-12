// @vitest-environment happy-dom
import { Application } from "@hotwired/stimulus"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { serverTemplate } from "../lib/server_html"
import WantedTableController, { type WantedStrings } from "./wanted_table_controller"

const STRINGS: WantedStrings = {
  amount: "%{amount} PiCoins",
  entrusted: { one: "1 card entrusted", other: "%{count} cards entrusted" },
  listed: { one: "1 card at the starting price", other: "%{count} cards at the starting price" },
  allEntrust: "ENTRUST ALL ANYWAY · %{amount}",
  status: "You receive %{amount} now.",
  overCap: { one: "%{count} copy over: %{cards}.", other: "%{count} copies over: %{cards}." },
  overSlots: { one: "%{count} auction too many.", other: "%{count} auctions too many." },
}

const attr = (value: unknown): string => JSON.stringify(value).replace(/"/g, "&quot;")

const TOTALS = {
  now: 0,
  entrusted: 0,
  listed: 1,
  listedGross: 78,
  listedCommission: 7,
  listedAmount: 71,
  stamps: 20,
  allEntrust: 50,
  over: 0,
  overTitles: [],
  overSlots: 0,
}

const choice = (value: string, checked: boolean): string =>
  `<input type="radio" name="lines[0][choice]" value="${value}" ${checked ? "checked" : ""} data-action="change->wanted-table#choose">`

const markup = (): string => `
  <form id="table" data-controller="wanted-table" data-action="keydown.enter->wanted-table#holdEnter"
        data-wanted-table-locale-value="en" data-wanted-table-preview-url-value="/en/market/entrust/wanted/preview"
        data-wanted-table-totals-value="${attr(TOTALS)}" data-wanted-table-strings-value="${attr(STRINGS)}">
    <input type="hidden" name="selection" value="a:1">
    <table>
      <tbody data-wanted-table-target="line" data-ref="a">
        <tr><td>
          ${choice("auction", true)}${choice("entrust", false)}
          <div data-wanted-table-target="auction">
            <input id="start" name="lines[0][starting_price]" value="78" data-wanted-table-target="start" data-action="input->wanted-table#typeStart">
          </div>
        </td></tr>
      </tbody>
    </table>
    <button id="all" type="submit" name="all" value="1">ENTRUST ALL ANYWAY</button>
    <dialog id="dialog"></dialog>
  </form>`

let application: Application

const radio = (value: string): HTMLInputElement =>
  document.querySelector<HTMLInputElement>(`input[type="radio"][value="${value}"]`)!

const pick = (value: string): void => {
  radio(value).checked = true
  radio(value).dispatchEvent(new Event("change", { bubbles: true }))
}

const press = (target: Element, key: string): KeyboardEvent => {
  const event = new KeyboardEvent("keydown", { key, bubbles: true, cancelable: true })
  target.dispatchEvent(event)
  return event
}

const openPopover = (): void => {
  const query = document.querySelector.bind(document)
  vi.spyOn(document, "querySelector").mockImplementation(((selector: string) =>
    selector.includes(":popover-open") ? document.body : query(selector)) as typeof document.querySelector)
}

const asked: URL[] = []

const mount = async (): Promise<void> => {
  asked.length = 0
  vi.stubGlobal("fetch", async (url: string) => {
    asked.push(new URL(url, "https://gameble.test"))
    return { ok: true, json: async () => TOTALS }
  })
  document.body.replaceChildren(serverTemplate(markup()).content)
  application = new Application()
  application.register("wanted-table", WantedTableController)
  application.start()
  await new Promise((resolve) => setTimeout(resolve, 0))
}

afterEach(() => {
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
  vi.useRealTimers()
  application.unload("wanted-table")
  application.stop()
})

describe("the figures of the wanted table", () => {
  it("shows the choices the server drew without asking it", async () => {
    await mount()
    expect(radio("auction").checked).toBe(true)
    expect(document.querySelector<HTMLInputElement>("#start")!.value).toBe("78")
    expect(asked).toHaveLength(0)
  })

  it("asks the server for the totals of the whole form once a choice moves", async () => {
    await mount()
    pick("entrust")
    await vi.waitFor(() => expect(asked).toHaveLength(1))
    expect(asked[0].pathname).toBe("/en/market/entrust/wanted/preview")
    expect(asked[0].searchParams.get("selection")).toBe("a:1")
    expect(asked[0].searchParams.get("lines[0][choice]")).toBe("entrust")
  })

  it("asks once the typing of a price rests", async () => {
    await mount()
    vi.useFakeTimers()
    const start = document.querySelector<HTMLInputElement>("#start")!
    for (const value of ["9", "90", "900"]) {
      start.value = value
      start.dispatchEvent(new Event("input", { bubbles: true }))
      await vi.advanceTimersByTimeAsync(50)
    }
    expect(asked).toHaveLength(0)

    await vi.advanceTimersByTimeAsync(300)
    expect(asked).toHaveLength(1)
    expect(asked[0].searchParams.get("lines[0][starting_price]")).toBe("900")
  })
})

describe("Enter in the wanted table", () => {
  beforeEach(() => mount())

  it("never submits from a field, whose form's first button entrusts every line", () => {
    expect(press(document.getElementById("start")!, "Enter").defaultPrevented).toBe(true)
  })

  it("still presses a focused button", () => {
    expect(press(document.getElementById("all")!, "Enter").defaultPrevented).toBe(false)
  })
})

describe("Escape in the wanted table", () => {
  beforeEach(() => mount())

  it("passes while the choices are the ones the table drew", () => {
    expect(radio("auction").checked).toBe(true)
    expect(press(document.body, "Escape").defaultPrevented).toBe(false)
  })

  it("is swallowed once a choice moved, so it never drops the choices", () => {
    pick("entrust")
    expect(press(document.body, "Escape").defaultPrevented).toBe(true)
  })

  it("reaches an open dialog", () => {
    pick("entrust")
    document.getElementById("dialog")!.setAttribute("open", "")
    expect(press(document.getElementById("dialog")!, "Escape").defaultPrevented).toBe(false)
  })

  it("reaches an open popover", () => {
    pick("entrust")
    openPopover()
    expect(press(document.body, "Escape").defaultPrevented).toBe(false)
  })
})

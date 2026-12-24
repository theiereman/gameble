import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import saleFilter from "../../../test/frontend_fixtures/sale_filter.html?raw"
import filtered from "../../../test/frontend_fixtures/sale_results_filtered.html?raw"
import saleForm from "../../../test/frontend_fixtures/sale_form.html?raw"
import pricedForm from "../../../test/frontend_fixtures/sale_form_priced.html?raw"
import { serverTemplate } from "../lib/server_html"
import { fakeFetch } from "../test/fake_fetch"
import { useFakeTimers } from "../test/fake_timers"
import { mount } from "../test/mount"
import AmountFieldController from "./amount_field_controller"
import BottomSheetController from "./bottom_sheet_controller"
import CopyFiltersController from "./copy_filters_controller"
import ListingFieldsController from "./listing_fields_controller"
import ListingFormController from "./listing_form_controller"
import ListingGridController from "./listing_grid_controller"
import ListingSummaryController from "./listing_summary_controller"

const CONTROLLERS = {
  "listing-form": ListingFormController,
  "listing-grid": ListingGridController,
  "listing-fields": ListingFieldsController,
  "listing-summary": ListingSummaryController,
  "copy-filters": CopyFiltersController,
  "amount-field": AmountFieldController,
  "bottom-sheet": BottomSheetController,
}

const settle = async () => {
  for (let turn = 0; turn < 5; turn++) await Promise.resolve()
}

const ref = () => document.querySelector<HTMLInputElement>('input[name="ref"]')!
const start = () => document.querySelector<HTMLInputElement>("#sale-start")!
const cells = () => Array.from(document.querySelectorAll<HTMLElement>(".sale-cell"))
const received = () => document.querySelector(".sale-line--received .picoin-amount__figure")?.textContent?.trim()

// What the filter form's GET answers into the results frame: the frame's content replaces the grid.
function filterGrid() {
  const answered = serverTemplate(filtered).content.querySelector("turbo-frame#sale-results")!
  document.querySelector("turbo-frame#sale-results")!.replaceChildren(...answered.childNodes)
}

const errors: string[] = []

// happy-dom hands Stimulus a second object for the same form, which connects without the form's children.
const SECOND_FORM_OBJECT = /Missing target element "start" for "listing-form"/

describe("the sale page on the server's markup", () => {
  afterEach(() => {
    expect(errors.filter((error) => !SECOND_FORM_OBJECT.test(error))).toEqual([])
  })

  beforeEach(async () => {
    useFakeTimers()
    fakeFetch({
      "GET /en/market/sell/preview": {
        body: JSON.stringify({ commission: 10, received: 90, opening: null, left: [] }),
        headers: { "Content-Type": "application/json" },
      },
    })
    vi.stubGlobal("matchMedia", (query: string) => ({
      matches: true,
      media: query,
      addEventListener() {},
      removeEventListener() {},
    }))
    errors.length = 0
    vi.spyOn(console, "error").mockImplementation((_format, message, error) => {
      errors.push(`${message}: ${error}`)
    })
    await mount(saleForm, CONTROLLERS)
    await settle()
  })

  it("starts on the edition the page chose, with its minimum in the hint", () => {
    expect(ref().value).toBe("blue-depths:1")
    expect(cells().find((cell) => cell.getAttribute("aria-selected") === "true")?.dataset.ref).toBe("blue-depths:1")
    expect(document.querySelector("#sale-start-hint")?.textContent).toContain("78")
  })

  it("holds the form in the open sheet on a phone, named after the chosen edition", () => {
    const sheet = document.querySelector<HTMLDialogElement>("#sale-sheet")!

    expect(sheet.open).toBe(true)
    expect(sheet.contains(start())).toBe(true)
    expect(sheet.querySelector(".modal__info")?.textContent?.trim()).toBe("Blue Depths")
  })

  it("shows the price of whichever edition is chosen", async () => {
    await mount(pricedForm, CONTROLLERS)
    await settle()
    const price = () => document.querySelector(".sale-price")!.textContent!.replace(/\s+/g, " ").trim()
    const choose = async (edition: string) => {
      document.querySelector<HTMLElement>(`.sale-cell[data-ref="${edition}"]`)!.click()
      await settle()
    }
    expect(price()).toContain("150")
    expect(price()).toContain("5 sales")

    await choose("portal:1")
    expect(price()).toContain("800")
    expect(price()).toContain("3 sales")

    await choose("blue-depths:1")
    expect(price()).toContain("150")
  })

  it("keeps the chosen edition, its typed start and the amount received when a filter hides its cell", async () => {
    start().value = "100"
    start().dispatchEvent(new Event("input", { bubbles: true }))
    vi.advanceTimersByTime(300)
    await settle()
    expect(received()).toBe("90")

    filterGrid()
    await settle()

    expect(cells().map((cell) => cell.dataset.ref)).toEqual(["portal:1"])
    expect(cells().some((cell) => cell.getAttribute("aria-selected") === "true")).toBe(false)
    expect(ref().value).toBe("blue-depths:1")
    expect(start().value).toBe("100")
    expect(received()).toBe("90")
  })

  it("reloads the grid through the filter form once the typing in the search pauses", async () => {
    document.body.append(serverTemplate(saleFilter).content)
    let sent = 0
    document.querySelector("#sale-filter")!.addEventListener("submit", (event) => {
      event.preventDefault()
      sent += 1
    })
    const search = document.querySelector<HTMLInputElement>("#sale-search")!

    search.value = "portal"
    search.dispatchEvent(new Event("input", { bubbles: true }))
    vi.advanceTimersByTime(200)
    expect(sent).toBe(0)

    vi.advanceTimersByTime(60)
    expect(sent).toBe(1)
  })
})

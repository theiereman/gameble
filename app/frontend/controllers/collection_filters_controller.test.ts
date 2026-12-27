import type { Application } from "@hotwired/stimulus"
import { beforeEach, describe, expect, it, vi } from "vitest"
import libraryFilters from "../../../test/frontend_fixtures/library_filters.html?raw"
import libraryResults from "../../../test/frontend_fixtures/library_results_none.html?raw"
import marketFilters from "../../../test/frontend_fixtures/market_filters.html?raw"
import wantedFilters from "../../../test/frontend_fixtures/wanted_filters.html?raw"
import { serverTemplate } from "../lib/server_html"
import { useFakeTimers } from "../test/fake_timers"
import { fakeTurbo } from "../test/fake_turbo"
import { mount } from "../test/mount"
import CollectionFiltersController from "./collection_filters_controller"

const mountFilters = (html: string) => mount(html, { "collection-filters": CollectionFiltersController })

function submissions(): { count: number; frames: (string | undefined)[] } {
  const seen = { count: 0, frames: [] as (string | undefined)[] }
  document.querySelector("form")?.addEventListener("submit", (event) => {
    event.preventDefault()
    seen.count += 1
    seen.frames.push(event.submitter?.dataset.turboFrame)
  })
  return seen
}

function chip(name: string, value: string): HTMLInputElement {
  const box = document.querySelector<HTMLInputElement>(`input[name="${name}"][value="${value}"]`)
  if (!box) throw new Error(`no chip ${name}=${value}`)
  return box
}

function toggle(box: HTMLInputElement) {
  box.checked = !box.checked
  box.dispatchEvent(new Event("change", { bubbles: true }))
}

function type(field: HTMLInputElement, text: string) {
  field.value = text
  field.dispatchEvent(new Event("input", { bubbles: true }))
}

function pastille(name: string): HTMLElement {
  const badge = document.querySelector<HTMLElement>(
    `[data-collection-filters-target="pastilleCount"][data-groups~="${name}"]`,
  )
  if (!badge) throw new Error(`no pastille ${name}`)
  return badge
}

const count = (name: string) => pastille(name).querySelector("[data-pastille-number]")?.textContent
const clear = () => document.querySelector<HTMLElement>(".filters__clear")!

// Stimulus' document-level actions do not fire under happy-dom, so the handler is called as the action would.
function frameLoaded(id: string): Event {
  const event = new Event("turbo:frame-load")
  Object.defineProperty(event, "target", { value: document.getElementById(id) })
  return event
}

describe("the library filter row", () => {
  let application: Application

  beforeEach(async () => {
    useFakeTimers()
    application = await mountFilters(libraryFilters)
  })

  it("counts a ticked chip on its pastille, shows Clear all and reloads the grid once", () => {
    const sent = submissions()
    expect(pastille("rarity").hidden).toBe(true)
    expect(clear().hidden).toBe(true)

    toggle(chip("rarity[]", "rare"))

    expect(pastille("rarity").hidden).toBe(false)
    expect(count("rarity")).toBe("1")
    expect(clear().hidden).toBe(false)
    expect(sent.count).toBe(1)
  })

  it("lets a state replace All, and falls back to All when the last one is unticked", () => {
    toggle(chip("state[]", "owned"))
    expect(chip("state[]", "all").checked).toBe(false)
    expect(count("state")).toBe("1")

    toggle(chip("state[]", "missing"))
    expect(count("state")).toBe("2")

    toggle(chip("state[]", "owned"))
    toggle(chip("state[]", "missing"))
    expect(chip("state[]", "all").checked).toBe(true)
    expect(pastille("state").hidden).toBe(true)
    expect(clear().hidden).toBe(true)
  })

  it("narrows by the search only once the typing pauses, and starts the pause over on each key", () => {
    const sent = submissions()
    const search = document.querySelector<HTMLInputElement>("#collection-search")!

    type(search, "por")
    expect(clear().hidden).toBe(false)
    vi.advanceTimersByTime(200)
    type(search, "portal")
    vi.advanceTimersByTime(200)
    expect(sent.count).toBe(0)

    vi.advanceTimersByTime(50)
    expect(sent.count).toBe(1)
  })

  it("does not search while an input method is composing", () => {
    const sent = submissions()
    const search = document.querySelector<HTMLInputElement>("#collection-search")!
    search.value = "ポ"
    search.dispatchEvent(new InputEvent("input", { bubbles: true, isComposing: true }))

    vi.advanceTimersByTime(1000)

    expect(sent.count).toBe(0)
  })

  it("clears every filter in place: unticks the chips, empties the search, falls back to All and loads the clear link into the grid", () => {
    const turbo = fakeTurbo()
    const sent = submissions()
    toggle(chip("rarity[]", "rare"))
    toggle(chip("state[]", "missing"))
    type(document.querySelector<HTMLInputElement>("#collection-search")!, "portal")
    chip("set_kind", "ufo").checked = true
    document.querySelector<HTMLInputElement>("#collection-set-search")!.value = "hor"
    sent.count = 0
    sent.frames.length = 0

    clear().click()

    expect(chip("rarity[]", "rare").checked).toBe(false)
    expect(chip("state[]", "missing").checked).toBe(false)
    expect(chip("state[]", "all").checked).toBe(true)
    expect(document.querySelector<HTMLInputElement>("#collection-search")!.value).toBe("")
    expect(pastille("rarity").hidden).toBe(true)
    expect(pastille("state").hidden).toBe(true)
    expect(clear().hidden).toBe(true)
    expect(chip("set_kind", "theme").checked).toBe(true)
    expect(document.querySelector<HTMLInputElement>("#collection-set-search")!.value).toBe("")
    vi.advanceTimersByTime(1000)
    expect(sent.frames).toEqual(["collection-set-options"])
    expect(turbo.visit).toHaveBeenCalledOnce()
    expect(turbo.visit).toHaveBeenCalledWith("http://localhost:3000/en/library/cards", {
      frame: "collection-results",
      action: "advance",
    })
  })

  it("leaves a click that opens the clear link elsewhere to the browser", () => {
    const turbo = fakeTurbo()
    const sent = submissions()
    toggle(chip("rarity[]", "rare"))
    sent.count = 0

    clear().dispatchEvent(new MouseEvent("click", { bubbles: true, cancelable: true, ctrlKey: true }))

    expect(chip("rarity[]", "rare").checked).toBe(true)
    expect(sent.count).toBe(0)
    expect(turbo.visit).not.toHaveBeenCalled()
  })

  it("copies the status of the reloaded grid into every filter sheet", () => {
    document.body.append(serverTemplate(libraryResults).content)

    const form = document.querySelector("form")!
    const controller = application.getControllerForElementAndIdentifier(
      form,
      "collection-filters",
    ) as CollectionFiltersController
    controller.resultsLoaded(frameLoaded("collection-results"))

    const statuses = document.querySelectorAll('[data-collection-filters-target="sheetStatus"]')
    expect(statuses.length).toBeGreaterThan(0)
    for (const status of statuses) expect(status.textContent).toBe("No card shown")
  })
})

describe("the market filters", () => {
  let application: Application

  beforeEach(async () => {
    useFakeTimers()
    application = await mountFilters(marketFilters)
  })

  it("counts hiding one's own sales on More and reloads the listings, then drops the count again", () => {
    const sent = submissions()
    expect(pastille("mine").hidden).toBe(true)

    toggle(chip("hide_mine", "1"))
    expect(pastille("mine").hidden).toBe(false)
    expect(count("mine")).toBe("1")

    toggle(chip("hide_mine", "1"))
    expect(pastille("mine").hidden).toBe(true)
    expect(sent.count).toBe(2)
  })

  it("reloads the listings once a price bound is committed", async () => {
    const sent = submissions()
    const max = document.querySelector<HTMLInputElement>("#max_price")!

    max.value = "10000"
    max.dispatchEvent(new Event("change", { bubbles: true }))
    await vi.advanceTimersByTimeAsync(1000)

    expect(sent.count).toBe(1)
  })

  it("clears the chips, the price bounds and the wanted chip, and loads the clear link that keeps the order", () => {
    const turbo = fakeTurbo()
    const sent = submissions()
    toggle(chip("hide_mine", "1"))
    toggle(chip("wanted", "1"))
    const max = document.querySelector<HTMLInputElement>("#max_price")!
    max.value = "10000"
    sent.frames.length = 0

    clear().click()

    expect(chip("hide_mine", "1").checked).toBe(false)
    expect(chip("wanted", "1").checked).toBe(false)
    expect(max.value).toBe("")
    expect(pastille("mine").hidden).toBe(true)
    expect(clear().hidden).toBe(true)
    expect(sent.frames).toEqual(["collection-set-options"])
    expect(turbo.visit).toHaveBeenCalledWith("http://localhost:3000/en/market?sort=ending", {
      frame: "collection-results",
      action: "advance",
    })
  })

  it("clears with the order and the seasons chosen in the listings since the page loaded", () => {
    const turbo = fakeTurbo()
    document.body.append(
      serverTemplate(
        '<turbo-frame id="collection-results">' +
          '<input type="hidden" name="sort" value="price_asc" form="market-filters">' +
          '<input type="hidden" name="season[]" value="3" form="market-filters">' +
          "</turbo-frame>",
      ).content,
    )
    const form = document.querySelector("form")!
    const controller = application.getControllerForElementAndIdentifier(
      form,
      "collection-filters",
    ) as CollectionFiltersController
    controller.resultsLoaded(frameLoaded("collection-results"))
    expect(clear().hidden).toBe(false)

    clear().click()

    expect(document.querySelector('input[type="hidden"][name="season[]"]')).toBeNull()
    expect(clear().hidden).toBe(true)
    expect(turbo.visit).toHaveBeenCalledWith("http://localhost:3000/en/market?sort=price_asc", {
      frame: "collection-results",
      action: "advance",
    })
  })

  it("ticks the row chip from its copy at the top of More, and counts it only on the narrow More", () => {
    const sent = submissions()
    const copy = document.querySelector<HTMLInputElement>(
      '.market-filters__sheet-toggles input[data-mirrors="hide_mine"]',
    )!

    toggle(copy)

    expect(chip("hide_mine", "1").checked).toBe(true)
    expect(document.querySelector(".market-filters__count-narrow")?.hasAttribute("hidden")).toBe(false)
    expect(document.querySelector(".market-filters__count-wide")?.hasAttribute("hidden")).toBe(true)
    expect(sent.count).toBe(1)
  })

  it("ticks the copy in More when the row chip is ticked, and unticks both on clear", () => {
    fakeTurbo()
    submissions()
    const copy = document.querySelector<HTMLInputElement>(
      '.market-filters__sheet-toggles input[data-mirrors="wanted"]',
    )!

    toggle(chip("wanted", "1"))
    expect(copy.checked).toBe(true)

    clear().click()
    expect(copy.checked).toBe(false)
    expect(chip("wanted", "1").checked).toBe(false)
  })

  it("counts the wanted chip on More", () => {
    const sent = submissions()

    toggle(chip("wanted", "1"))

    expect(count("mine")).toBe("1")
    expect(sent.count).toBe(1)
  })
})

describe("the wanted cards' filters", () => {
  beforeEach(async () => {
    await mountFilters(wantedFilters)
  })

  it("reloads the list on each choice, and counts the rarity and the copies on More but not the kind nor All", () => {
    const sent = submissions()
    const choose = (name: string, value: string) => {
      const radio = chip(name, value)
      radio.checked = true
      radio.dispatchEvent(new Event("change", { bubbles: true }))
    }

    choose("kind", "orders")
    expect(pastille("rarity").hidden).toBe(true)

    choose("rarity", "epic")
    choose("copies", "2")
    expect(count("rarity")).toBe("2")

    choose("copies", "")
    expect(count("rarity")).toBe("1")
    expect(sent.count).toBe(4)
  })
})

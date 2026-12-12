import { beforeEach, describe, expect, it } from "vitest"
import deckFilters from "../../../test/frontend_fixtures/deck_filters.html?raw"
import { mount } from "../test/mount"
import CollectionFiltersController from "./collection_filters_controller"
import DeckFiltersController from "./deck_filters_controller"
import RangeSliderController from "./range_slider_controller"

const thumb = (name: string): HTMLInputElement => document.querySelector<HTMLInputElement>(`input[name="${name}"]`)!
const slider = (name: string): HTMLElement => thumb(name).closest<HTMLElement>(".range-slider")!
const shown = (name: string): string | null => slider(name).querySelector("output")!.textContent
const badge = (): HTMLElement => document.querySelector<HTMLElement>('[data-groups="stats"]')!

function slide(name: string, value: string, event = "change"): void {
  thumb(name).value = value
  thumb(name).dispatchEvent(new Event("input", { bubbles: true }))
  if (event === "change") thumb(name).dispatchEvent(new Event("change", { bubbles: true }))
}

describe("the value range sliders", () => {
  let submitted = 0

  beforeEach(async () => {
    submitted = 0
    await mount(`<div data-controller="deck-filters">${deckFilters}</div>`, {
      "collection-filters": CollectionFiltersController,
      "deck-filters": DeckFiltersController,
      "range-slider": RangeSliderController,
    })
    document.querySelector("form")!.addEventListener("submit", (event) => {
      event.preventDefault()
      submitted += 1
    })
  })

  it("shows the span as a thumb moves and filters only once it is released", () => {
    slide("min_cost", "5", "input")
    expect(shown("min_cost")).toBe("5 – 16")
    expect(submitted).toBe(0)

    slide("min_cost", "6")
    expect(submitted).toBe(1)
    expect(badge().textContent).toContain("1")
    expect(badge().hidden).toBe(false)
  })

  it("lets met thumbs part downwards, and orders them once released", () => {
    slide("min_attack", "8")
    slide("max_attack", "8")
    slide("max_attack", "3", "input")
    expect(shown("min_attack")).toBe("3 – 8")

    slide("max_attack", "3")
    expect([thumb("min_attack").value, thumb("max_attack").value]).toEqual(["3", "8"])
  })

  it("drops the limit of a thumb back at its end", () => {
    slide("max_defence", "6")
    slide("max_defence", "10")
    expect(badge().hidden).toBe(true)
  })

  it("goes back to the whole ranges on clear", () => {
    slide("min_attack", "3")
    slide("max_cost", "9")
    document.querySelector<HTMLButtonElement>(".filters__clear")!.click()
    expect([shown("min_attack"), shown("min_cost")]).toEqual(["1 – 10", "2 – 16"])
    expect(badge().hidden).toBe(true)
  })
})

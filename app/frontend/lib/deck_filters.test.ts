// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from "vitest"
import { reloadOnChange } from "./collection_filters"
import type { Card, Rules } from "./deck_editor"
import { clearFilters, creditsFor, followCredits, resetValues, valuesMoved } from "./deck_filters"

const card = (ref: string, cost: number): Card => ({
  ref,
  game: ref,
  title: ref,
  cost,
  attack: cost,
  defence: 1,
  rarity: "common",
})
const rules: Rules = { budget: 85, places: 12, required: 8, turnBudget: 20 }

const form = (fits: boolean): { form: HTMLFormElement; credits: HTMLInputElement; submit: () => number } => {
  const element = document.createElement("form")
  const field = (type: string, name: string, value: string): HTMLInputElement =>
    Object.assign(document.createElement("input"), { type, name, value })
  element.append(
    field("hidden", "credits", "85"),
    field("checkbox", "fits", "1"),
    Object.assign(field("range", "min_cost", ""), { min: "2", max: "16", value: "3" }),
  )
  element.querySelector<HTMLInputElement>('[name="fits"]')!.checked = fits
  document.body.append(element)
  const submit = vi.fn()
  element.requestSubmit = submit
  const credits = element.querySelector<HTMLInputElement>('[name="credits"]')!
  return { form: element, credits, submit: () => submit.mock.calls.length }
}

const settled = (): Promise<void> => new Promise((resolve) => queueMicrotask(resolve))

afterEach(() => document.body.replaceChildren())

describe("the filter fields", () => {
  it("reloads the list when a value bound changes", () => {
    expect(reloadOnChange({ type: "range", name: "min_attack" })).toBe("grid")
  })
})

describe("the credits a card must fit in", () => {
  it("is what the deck leaves of the budget", () => {
    expect(creditsFor([card("a", 50), card("b", 30)], rules, null)).toBe(5)
  })

  it("counts what the replaced card frees", () => {
    expect(creditsFor([card("a", 50), card("b", 30)], rules, 1)).toBe(35)
  })

  it("takes any cheaper card in place of one of a deck over the budget", () => {
    expect(creditsFor([card("a", 80), card("b", 30)], rules, 1)).toBe(29)
  })

  it("reloads the list only when it changes and the filter is on", async () => {
    const on = form(true)
    followCredits(on.credits, 85)
    followCredits(on.credits, 40)
    await settled()
    expect(on.credits.value).toBe("40")
    expect(on.submit()).toBe(1)

    const off = form(false)
    followCredits(off.credits, 40)
    await settled()
    expect(off.credits.value).toBe("40")
    expect(off.submit()).toBe(0)
  })

  it("waits for the end of a drag", () => {
    const { credits } = form(true)
    document.body.append(Object.assign(document.createElement("div"), { className: "deck-drag-ghost" }))
    followCredits(credits, 40)
    expect(credits.value).toBe("85")
  })

  it("is dropped with every other filter on clear", () => {
    const { form: element } = form(true)
    const changed = vi.fn()
    element.addEventListener("change", changed)
    clearFilters(element)
    expect(element.querySelector<HTMLInputElement>('[name="fits"]')!.checked).toBe(false)
    expect(element.querySelector<HTMLInputElement>('[name="min_cost"]')!.value).toBe("2")
    expect(changed).toHaveBeenCalledOnce()
  })
})

describe("the value sliders' reset", () => {
  const sliders = () => {
    const group = document.createElement("div")
    const slider = (name: string, value: string) =>
      Object.assign(document.createElement("input"), { type: "range", name, min: "0", max: "10", value })
    group.append(
      slider("min_attack", "0"),
      slider("max_attack", "10"),
      slider("min_cost", "0"),
      slider("max_cost", "10"),
    )
    document.body.replaceChildren(group)
    return group
  }

  it("counts the values as moved once a slider leaves its bound", () => {
    const group = sliders()
    expect(valuesMoved(group)).toBe(false)

    group.querySelector<HTMLInputElement>('[name="max_cost"]')!.value = "6"

    expect(valuesMoved(group)).toBe(true)
  })

  it("puts every slider back to its bound, reloads once and keeps the focus on the first slider", () => {
    const group = sliders()
    group.querySelector<HTMLInputElement>('[name="min_attack"]')!.value = "4"
    group.querySelector<HTMLInputElement>('[name="max_cost"]')!.value = "6"
    const changed = vi.fn()
    group.addEventListener("change", changed)

    resetValues(group)

    expect(valuesMoved(group)).toBe(false)
    expect(changed).toHaveBeenCalledOnce()
    expect(document.activeElement).toBe(group.querySelector('[name="min_attack"]'))
  })
})

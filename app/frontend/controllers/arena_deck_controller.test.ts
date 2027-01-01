// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import editorHtml from "../../../test/frontend_fixtures/arena_deck_editor.html?raw"
import { mount } from "../test/mount"
import ArenaDeckController from "./arena_deck_controller"

const boxes = () => [...document.querySelectorAll<HTMLInputElement>("input[name='cards[]']")]
const locked = () => document.querySelector<HTMLInputElement>(".arena-pick--locked input")!
const spare = () => boxes().find((box) => !box.checked && box !== locked())!
const shownPicks = () =>
  [...document.querySelectorAll<HTMLElement>("[data-arena-deck-target=pick]")].filter((pick) => !pick.hidden)
const freeSlots = () =>
  [...document.querySelectorAll<HTMLElement>("[data-arena-deck-target=slot]")].filter((slot) => !slot.hidden).length
const checkedSlugs = () => boxes().flatMap((box) => (box.checked ? [box.value] : []))
const count = () => document.querySelector("[data-arena-deck-target=count]")!.textContent

describe("the season deck editor on the server markup", () => {
  it("stops at fifteen games, frees a pick when one is dropped, and keeps unowned games locked", async () => {
    await mount(editorHtml, { "arena-deck": ArenaDeckController })
    const free = spare()
    expect([count(), free.disabled, locked().disabled]).toEqual(["15", true, true])

    boxes()
      .find((box) => box.checked)!
      .click()

    expect([count(), free.disabled, locked().disabled]).toEqual(["14", false, true])

    free.click()

    expect(count()).toBe("15")
    expect(
      boxes()
        .filter((box) => !box.checked)
        .every((box) => box.disabled),
    ).toBe(true)
  })

  it("shows the chosen games in the bar, and a click on one takes it out of the deck", async () => {
    await mount(editorHtml, { "arena-deck": ArenaDeckController })
    const free = spare()
    const [first, second] = shownPicks()
    expect([shownPicks().map((pick) => pick.dataset.slug), freeSlots()]).toEqual([checkedSlugs(), 0])

    first.querySelector("button")!.click()

    expect(checkedSlugs()).not.toContain(first.dataset.slug)
    expect([count(), shownPicks().length, freeSlots(), free.disabled]).toEqual(["14", 14, 1, false])
    expect(document.activeElement).toBe(second.querySelector("button"))

    free.click()

    expect([shownPicks().map((pick) => pick.dataset.slug), freeSlots()]).toEqual([checkedSlugs(), 0])
  })

  it("swaps the deck's legendary for the one just chosen, even in a full deck", async () => {
    await mount(editorHtml, { "arena-deck": ArenaDeckController })
    const first = boxes().find((box) => box.dataset.rarity === "legendary")!
    const second = spare()
    second.dataset.rarity = "legendary"
    first.dispatchEvent(new Event("input", { bubbles: true }))
    expect([count(), first.checked, second.disabled]).toEqual(["15", true, false])

    second.click()

    expect([count(), first.checked, second.checked, first.disabled]).toEqual(["15", false, true, false])
  })
})

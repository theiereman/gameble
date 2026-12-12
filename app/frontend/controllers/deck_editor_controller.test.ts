// @vitest-environment happy-dom
import { beforeEach, describe, expect, it, vi } from "vitest"
import editor from "../../../test/frontend_fixtures/deck_editor.html?raw"
import { fakeTurbo } from "../test/fake_turbo"
import { mount } from "../test/mount"

const one = <T extends HTMLElement = HTMLElement>(selector: string) => document.querySelector<T>(selector)!
const all = <T extends HTMLElement = HTMLElement>(selector: string) =>
  Array.from(document.querySelectorAll<T>(selector))

const entries = (title: string) => all<HTMLButtonElement>(`.deck-entry__button[data-title="${title}"]`)
const entry = (title: string) => entries(title)[0]!
const place = (index: number) => all<HTMLButtonElement>(".deck-place")[index]!
const placeOf = (title: string) => one<HTMLButtonElement>(`.deck-place[data-title="${title}"]`)
const emptyPlace = () => one<HTMLButtonElement>(".deck-places__place:not([data-filled]) .deck-place")
const held = () => all(".deck-place").flatMap((button) => (button.dataset.title ? [button.dataset.title] : []))
const drafted = () => all<HTMLInputElement>('input[name="places[]"]').filter((field) => field.value)
const action = (name: string) =>
  all<HTMLButtonElement>("[data-selected] .deck-actions button").find((button) => button.textContent!.trim() === name)!

const text = (selector: string) => one(selector).textContent!.replace(/\s+/g, " ").trim()
const status = () => text(".deck-formation__status")
const credits = () => text(".deck-formation__credits")
const count = (selector: string) => all(selector).length
const overLine = () => one("[data-deck-editor-target=over]")
const saveButton = () => one<HTMLButtonElement>("[data-deck-editor-target=save] button")

const open = async (html = editor) => {
  await mount(html, "all")
  one<HTMLFormElement>("#deck-filters").requestSubmit = vi.fn()
}
const press = async (element: HTMLElement) => {
  element.click()
  await Promise.resolve()
}
const escape = (element: Element) =>
  element.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true }))
const swap = async (first: HTMLElement, second: HTMLElement) => {
  await press(first)
  await press(second)
}

beforeEach(async () => {
  fakeTurbo()
  await open()
})

describe("the deck editor on the server markup", () => {
  it("adds a card from its face, the draft following and the choice dropped", async () => {
    await press(entry("Game 09"))
    expect(entry("Game 09").closest("li")!.hasAttribute("data-selected")).toBe(true)
    await press(action("Add"))

    expect(status()).toBe("Game 09 joins the deck, cost 81 of 85")
    expect(count(".deck-places__place[data-filled]")).toBe(9)
    await vi.waitFor(() => expect(credits()).toContain("81 / 85"))
    expect(drafted()).toHaveLength(9)
    expect(count("[data-selected]")).toBe(0)
    expect(document.activeElement).toBe(entry("Game 09"))
  })

  it("takes cards out at any count, naming the place left empty", async () => {
    await press(placeOf("Game 01"))
    await press(action("Remove"))

    expect(status()).toBe("Game 01 leaves the deck, cost 63 of 85")
    expect(count(".deck-places__place[data-filled]")).toBe(7)
    expect(count('.deck-place[aria-label="Empty place, to complete"]')).toBe(1)
    expect(count('.deck-place[aria-label="Empty place, optional"]')).toBe(4)

    await press(placeOf("Game 02"))
    await press(action("Remove"))
    expect(count(".deck-places__place[data-filled]")).toBe(6)
  })

  it("swaps a card for another by two activations, in either order", async () => {
    await swap(placeOf("Game 01"), entry("Game 09"))
    expect(status()).toBe("Game 09 replaces Game 01, cost 72 of 85")
    expect(held()).toContain("Game 09")
    expect(held()).not.toContain("Game 01")

    await swap(entry("Game 01"), placeOf("Game 02"))
    expect(status()).toBe("Game 01 replaces Game 02, cost 72 of 85")
    expect(held()).not.toContain("Game 02")
    expect(placeOf("Game 01").getAttribute("aria-label")).toBe("Game 01, cost 9")
  })

  it("offers every card and place as a button, and drops the choice on Escape", async () => {
    expect([entry("Game 09").tagName, place(0).tagName]).toEqual(["BUTTON", "BUTTON"])

    await press(entry("Game 09"))
    escape(entry("Game 09"))

    expect(count("[data-selected]")).toBe(0)
  })

  it("refuses a card past the budget with the reason in words", async () => {
    await press(entry("Game 10"))
    expect(entry("Game 10").closest("li")!.getAttribute("data-refusal")).toBe("too_expensive")
    expect(entry("Game 10").closest("li")!.textContent).toContain("Too expensive")
    expect(action("Add").getAttribute("aria-disabled")).toBe("true")

    await press(emptyPlace())
    expect(status()).toBe("Too expensive")
    expect(count(".deck-places__place[data-filled]")).toBe(8)
  })

  it("takes another edition in place of its game's card, and refuses it beside that card", async () => {
    const [first, twin] = entries("Game 02")

    await swap(placeOf("Game 02"), twin!)
    expect(status()).toBe("Game 02 replaces Game 02, cost 72 of 85")
    expect(one(`.deck-place[data-ref="${twin!.dataset.ref}"]`)).not.toBeNull()

    await swap(placeOf("Game 04"), first!)
    expect(status()).toBe("Already in the deck")
    expect(held()).toContain("Game 04")
  })

  it("follows each change in what the first turn's budget lets the deck do", async () => {
    expect(text(".deck-formation__turn")).toBe("Turn 1 · budget 20 · 28 pairs of 28 can be placed together · no trio")

    await swap(placeOf("Game 01"), entry("Game 10"))

    expect(text(".deck-formation__turn")).toBe(
      "Turn 1 · budget 20 · 21 pairs of 28 can be placed together · no trio · 1 card can only be placed alone",
    )
    expect(text(".deck-formation__count")).toBe("8 cards · 8 to 12")
  })

  it("holds Save while the deck is over the budget, counting the points to remove", async () => {
    await open(editor.replace("&quot;budget&quot;:85", "&quot;budget&quot;:70"))

    expect(overLine().hidden).toBe(false)
    expect(text("[data-deck-editor-target=over]")).toBe("Over budget: 2 points to remove to get back to 70.")
    expect(saveButton().disabled).toBe(true)

    await press(placeOf("Game 01"))
    await press(action("Remove"))

    expect(overLine().hidden).toBe(true)
    expect(saveButton().disabled).toBe(false)
  })

  it("writes the typed name on the sheet as it changes", () => {
    const name = one<HTMLInputElement>("#deck-name")
    name.value = "Brouillon"
    name.dispatchEvent(new Event("input", { bubbles: true }))

    expect(text(".deck-sheet__name")).toBe("Brouillon")
  })

  it("narrows the list to what the deck leaves, the card focused through the reload keeping the focus", async () => {
    const form = one<HTMLFormElement>("#deck-filters")
    one<HTMLInputElement>('#deck-filters input[name="fits"]').checked = true

    await press(entry("Game 09"))
    action("Add").focus()
    await press(action("Add"))

    expect(one<HTMLInputElement>('#deck-filters input[name="credits"]').value).toBe("4")
    expect(form.requestSubmit).toHaveBeenCalledOnce()

    const frame = one("turbo-frame#collection-results")
    const reloaded = frame.cloneNode(true) as HTMLElement
    frame.replaceChildren(...Array.from(reloaded.childNodes))
    await Promise.resolve()
    frame.dispatchEvent(new CustomEvent("turbo:frame-load", { bubbles: true }))

    expect(document.activeElement).toBe(entry("Game 09"))
  })
})

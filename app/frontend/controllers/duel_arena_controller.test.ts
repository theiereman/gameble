// @vitest-environment happy-dom
import { beforeEach, describe, expect, it, vi } from "vitest"
import boardHtml from "../../../test/frontend_fixtures/arena_board.html?raw"
import { mount } from "../test/mount"
import DuelArenaController from "./duel_arena_controller"

const hand = () => [...document.querySelectorAll<HTMLButtonElement>(".arena-hand__card")]
const cost = (card: HTMLElement) => Number(card.dataset.cost)
const slot = (number: number) => document.querySelector<HTMLElement>(`.arena-row--mine [data-slot="${number}"]`)!
const energy = () => document.querySelector("[data-duel-arena-target=energy]")!.textContent
const announced = () => document.querySelector("[data-duel-arena-target=announce]")!.textContent
const filled = (name: string) =>
  [...document.querySelectorAll<HTMLInputElement>(`[name="cards[][${name}]"]`)]
    .filter((input) => !input.disabled)
    .map((input) => input.value)

const start = () => mount(boardHtml, { "duel-arena": DuelArenaController })

describe("the season duel board on the server markup", () => {
  beforeEach(() => {
    vi.restoreAllMocks()
  })

  it("plays a chosen card onto the open slot and spends its energy", async () => {
    await start()
    const card = hand()[0]

    card.click()
    expect(card.getAttribute("aria-pressed")).toBe("true")
    slot(2).click()

    expect(slot(2).contains(card)).toBe(true)
    expect(energy()).toBe(String(2 - cost(card)))
    expect(slot(2).classList).toContain("arena-slot--planned")
    expect(announced()).toContain(card.dataset.title)
  })

  it("leaves a closed slot empty and puts the card back down in the hand", async () => {
    await start()
    const card = hand()[0]

    card.click()
    slot(0).click()

    expect(slot(0).contains(card)).toBe(false)
    expect(energy()).toBe("2")
    expect(card.getAttribute("aria-pressed")).toBe("false")
  })

  it("gives a played card back to the hand when it is tapped again", async () => {
    await start()
    const card = hand()[0]
    card.click()
    slot(2).click()

    card.click()

    expect(document.querySelector("[data-duel-arena-target=fan]")!.contains(card)).toBe(true)
    expect(energy()).toBe("2")
    expect(slot(2).classList).not.toContain("arena-slot--planned")
  })

  it("ends the turn with the played cards in the form", async () => {
    await start()
    const submit = vi.spyOn(HTMLFormElement.prototype, "requestSubmit").mockImplementation(() => {})
    const card = hand()[0]
    card.click()
    slot(2).click()

    document.querySelector<HTMLButtonElement>("[data-duel-arena-target=endButton]")!.click()

    expect(submit).toHaveBeenCalledOnce()
    expect([filled("card"), filled("slot")]).toEqual([[card.dataset.index], ["2"]])
  })

  it("opens a card's details from its template", async () => {
    await start()
    const dialog = document.querySelector<HTMLDialogElement>("dialog")!
    dialog.showModal = vi.fn(() => dialog.setAttribute("open", ""))
    const card = hand()[1]

    card.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true }))

    expect(dialog.showModal).toHaveBeenCalledOnce()
    expect(dialog.querySelector(".arena-detail__title")!.textContent).toBe(card.dataset.title)
  })

  it("drops a card dragged with the pointer onto the slot under it", async () => {
    await start()
    const card = hand()[0]
    document.elementFromPoint = vi.fn(() => slot(2))
    const pointer = (type: string, x: number, init: PointerEventInit = {}) =>
      (type === "pointerdown" ? card : window).dispatchEvent(
        new PointerEvent(type, { bubbles: true, clientX: x, clientY: 0, button: 0, ...init }),
      )

    pointer("pointerdown", 0)
    pointer("pointermove", 40)
    expect(card.classList).toContain("arena-hand__card--dragging")
    expect(slot(2).classList).toContain("arena-slot--hovered")
    pointer("pointerup", 40)

    expect(slot(2).contains(card)).toBe(true)
    expect(card.classList).not.toContain("arena-hand__card--dragging")
    expect(energy()).toBe(String(2 - cost(card)))
  })
})

// @vitest-environment happy-dom
import { beforeEach, describe, expect, it, vi } from "vitest"
import boardHtml from "../../../test/frontend_fixtures/arena_board.html?raw"
import sheetsHtml from "../../../test/frontend_fixtures/arena_sheets.html?raw"
import { PRESS_MS } from "../lib/duel_arena_press"
import { END_TURN_SILENCED_KEY } from "../lib/end_turn_prompt"
import { onGameble } from "../lib/events"
import { mount } from "../test/mount"
import BottomSheetController from "./bottom_sheet_controller"
import DuelArenaController from "./duel_arena_controller"
import EndTurnPromptController from "./end_turn_prompt_controller"

const hand = () => [...document.querySelectorAll<HTMLButtonElement>(".arena-hand__card")]
const cost = (card: HTMLElement) => Number(card.dataset.cost)
const slot = (number: number) => document.querySelector<HTMLElement>(`.arena-row--mine [data-slot="${number}"]`)!
const energy = () => document.querySelector("[data-duel-arena-target=energy]")!.textContent
const announced = () => document.querySelector("[data-duel-arena-target=announce]")!.textContent
const filled = (name: string) =>
  [...document.querySelectorAll<HTMLInputElement>(`[name="cards[][${name}]"]`)]
    .filter((input) => !input.disabled)
    .map((input) => input.value)

const start = () =>
  mount(boardHtml + sheetsHtml, {
    "duel-arena": DuelArenaController,
    "bottom-sheet": BottomSheetController,
    "end-turn-prompt": EndTurnPromptController,
  })
const endButton = () => document.querySelector<HTMLButtonElement>("[data-duel-arena-target=endButton]")!
const prompt = () => document.querySelector<HTMLDialogElement>("[data-end-turn-prompt-target=dialog]")!
const setting = () => document.querySelector<HTMLInputElement>("[data-end-turn-prompt-target=setting]")!
const drop = (number: number) => slot(number).querySelector<HTMLButtonElement>(".arena-slot__drop")
const sheet = () => document.querySelector<HTMLDialogElement>("#arena-detail-sheet")!
const touch = (target: EventTarget, type: string, x = 0) =>
  target.dispatchEvent(
    new PointerEvent(type, { bubbles: true, pointerType: "touch", button: 0, clientX: x, clientY: 0 }),
  )
const spySubmit = () => vi.spyOn(HTMLFormElement.prototype, "requestSubmit").mockImplementation(() => {})
const answer = async (choice: string) => {
  prompt().close(choice)
  await vi.waitFor(() => expect(prompt().open).toBe(false))
  await Promise.resolve()
}

describe("the season duel board on the server markup", () => {
  beforeEach(() => {
    vi.restoreAllMocks()
    localStorage.clear()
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

  it("keeps a card dark on its way to the slot, and lights it again when it goes back to the hand", async () => {
    await start()
    const card = hand()[0]
    const flight = { onfinish: null }
    card.animate = vi.fn(() => flight as unknown as Animation)
    vi.spyOn(card, "getBoundingClientRect").mockReturnValue(new DOMRect(0, 0, 100, 150))
    card.click()
    slot(2).click()

    expect(card.querySelectorAll(".arena-kindle")).toHaveLength(1)
    card.click()
    expect(card.querySelector(".arena-kindle")).toBeNull()
  })

  it("lights a card that lands where another one fell on the turn before", async () => {
    await start()
    const card = hand()[0]
    const flight: { onfinish: (() => void) | null } = { onfinish: null }
    const fallen = document.createElement("span")
    fallen.className = "arena-slot__card arena-slot__fallen"
    slot(2).append(fallen)
    card.animate = vi.fn(() => flight as unknown as Animation)
    vi.spyOn(card, "getBoundingClientRect").mockReturnValue(new DOMRect(0, 0, 100, 150))
    card.click()
    slot(2).click()

    flight.onfinish!()

    await vi.waitFor(() => expect(card.querySelector(".arena-kindle")).toBeNull())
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

  it("shows the end button in gold while a card can still be played, in green once none can", async () => {
    await start()
    expect(endButton().classList).toContain("arena-console__end--early")

    hand()[0].click()
    slot(2).click()

    expect(endButton().classList).not.toContain("arena-console__end--early")
  })

  it("asks before ending a turn with a card left to play, and ends it only once confirmed", async () => {
    await start()
    const submit = spySubmit()

    endButton().click()
    expect(prompt().open).toBe(true)
    await answer("cancel")
    expect(submit).not.toHaveBeenCalled()

    endButton().click()
    await answer("confirm")
    expect(submit).toHaveBeenCalledOnce()
  })

  it("no longer asks once silenced, until the menu's option brings the question back", async () => {
    await start()
    const submit = spySubmit()
    endButton().click()
    document.querySelector<HTMLInputElement>("[data-end-turn-prompt-target=silence]")!.checked = true
    await answer("cancel")

    expect(localStorage.getItem(END_TURN_SILENCED_KEY)).toBe("1")
    expect(setting().checked).toBe(false)
    endButton().click()
    await vi.waitFor(() => expect(submit).toHaveBeenCalledOnce())
    expect(prompt().open).toBe(false)

    setting().click()
    expect(localStorage.getItem(END_TURN_SILENCED_KEY)).toBeNull()
  })

  it("opens a card's details in the sheet, with its name", async () => {
    await start()
    const card = hand()[1]

    card.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true }))

    const sheet = document.querySelector<HTMLDialogElement>("#arena-detail-sheet")!
    expect(sheet.open).toBe(true)
    expect(sheet.querySelector(".modal__title")!.textContent).toBe("Card details")
    expect(sheet.querySelector(".arena-detail__name")!.textContent).toBe(card.dataset.title)
    expect(sheet.querySelector(".arena-detail .arena-card")).not.toBeNull()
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

  it("places a card and takes it back from the keyboard, the focus following the card", async () => {
    await start()
    const card = hand()[0]
    expect(drop(0)).toBeNull()
    expect(drop(2)!.getAttribute("aria-label")).toBe("Slot 3")
    card.focus()
    card.click()

    drop(2)!.focus()
    drop(2)!.click()

    expect(slot(2).contains(card)).toBe(true)
    expect(drop(2)!.hidden).toBe(true)
    expect(document.activeElement).toBe(card)

    card.click()

    expect(drop(2)!.hidden).toBe(false)
    expect(document.activeElement).toBe(card)
  })

  it("gives the end button back and says so when the turn could not be sent", async () => {
    await start()
    spySubmit()
    const toasts: string[] = []
    const stop = onGameble("gameble:toast", ({ message }) => toasts.push(message))
    const card = hand()[0]
    card.click()
    slot(2).click()
    endButton().click()
    expect(endButton().disabled).toBe(true)

    document
      .querySelector(".arena-hand")!
      .dispatchEvent(new CustomEvent("turbo:submit-end", { bubbles: true, detail: { success: false } }))
    stop()

    expect(endButton().disabled).toBe(false)
    expect(slot(2).contains(card)).toBe(true)
    expect(toasts).toEqual(["Could not send your turn. Try again."])
  })

  it.each([
    ["held still, once though Android also fires contextmenu", 0, 1],
    ["moved", 40, 0],
  ])("opens a card's details on a touch %s, without selecting it", async (_, moved, openings) => {
    await start()
    vi.useFakeTimers()
    const card = hand()[0]
    const open = vi.spyOn(sheet(), "showModal")

    touch(card, "pointerdown")
    touch(window, "pointermove", moved)
    vi.advanceTimersByTime(PRESS_MS)
    if (openings) card.dispatchEvent(new MouseEvent("contextmenu", { bubbles: true, cancelable: true }))
    touch(window, "pointerup", moved)
    vi.useRealTimers()
    if (openings) card.dispatchEvent(new MouseEvent("click", { bubbles: true, detail: 1 }))

    expect(open).toHaveBeenCalledTimes(openings)
    expect(card.getAttribute("aria-pressed")).toBe("false")
  })
})

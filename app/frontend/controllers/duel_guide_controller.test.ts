// @vitest-environment happy-dom
import { beforeEach, describe, expect, it, vi } from "vitest"
import boardHtml from "../../../test/frontend_fixtures/guided_board.html?raw"
import handoverHtml from "../../../test/frontend_fixtures/guided_board_handover.html?raw"
import { mount } from "../test/mount"
import DuelArenaController from "./duel_arena_controller"
import DuelGuideController from "./duel_guide_controller"

const guide = () => document.querySelector<HTMLElement>("#arena-guide")!
let duels = 0
const asNewDuel = (html: string) =>
  html.replace(/duel-arena-token-value="[^"]*"/, `duel-arena-token-value="duel-${++duels}"`)
const start = async (html = boardHtml) => {
  await mount(asNewDuel(html), { "duel-guide": DuelGuideController, "duel-arena": DuelArenaController })
  await vi.waitFor(() => expect(guide().hidden).toBe(false))
}
const shown = () =>
  [...document.querySelectorAll<HTMLElement>("[data-duel-guide-target=step]")].filter((step) => !step.hidden)
const act = () => shown().map((step) => step.dataset.act)
const card = (index: number) => document.querySelector<HTMLElement>(`.arena-hand__card[data-index="${index}"]`)!
const slot = (number: number) => document.querySelector<HTMLElement>(`.arena-row--mine [data-slot="${number}"]`)!
const endButton = () => document.querySelector<HTMLButtonElement>(".arena-console__end")!
const readOn = () => shown()[0].querySelector("button")!.click()

describe("the guided duel on the server markup", () => {
  let submit: ReturnType<typeof vi.spyOn>

  beforeEach(() => {
    vi.restoreAllMocks()
    submit = vi.spyOn(HTMLFormElement.prototype, "requestSubmit").mockImplementation(() => {})
  })

  it("explains one thing at a time, points at it, and ends the turn once the asked card is played", async () => {
    await start()
    expect(act()).toEqual(["read"])
    expect(document.querySelector(".arena-track")!.hasAttribute("data-guide-lit")).toBe(true)

    readOn()
    expect(act()).toEqual(["play"])
    expect([card(0), slot(2)].every((lit) => lit.hasAttribute("data-guide-lit"))).toBe(true)

    card(0).click()
    slot(2).click()
    expect(act()).toEqual(["end"])
    endButton().click()
    expect(submit).toHaveBeenCalledOnce()
  })

  it("holds back a card or an end of turn it has not asked for yet", async () => {
    await start()
    card(0).click()
    slot(2).click()
    expect(slot(2).contains(card(0))).toBe(false)

    readOn()
    endButton().click()
    expect(submit).not.toHaveBeenCalled()
    expect(act()).toEqual(["play"])
  })

  it("asks for the card again when a fresh board puts it back in the hand", async () => {
    await start()
    readOn()
    card(0).click()
    slot(2).click()
    document.querySelector(".arena-hand__fan")!.append(card(0))

    slot(1).click()
    card(1).click()

    expect(act()).toEqual(["play"])
  })

  it("keeps quiet while the last turn plays back", async () => {
    await start()
    document.querySelector(".arena")!.classList.add("arena--replay")
    card(1).click()

    expect(guide().hidden).toBe(true)
  })

  describe("once the player finishes the duel alone", () => {
    const inHand = () => [...document.querySelectorAll<HTMLElement>(".arena-hand__fan .arena-hand__card")]
    const freeSlot = () => document.querySelector<HTMLElement>('.arena-row--mine .arena-slot[data-open="true"]')!

    beforeEach(() => start(handoverHtml))

    it("interrupts the duel until what just happened is read", () => {
      const [card] = inHand()
      card.click()
      freeSlot().click()
      expect(inHand()).toContain(card)

      readOn()
      expect(inHand().every((held) => held.hasAttribute("data-guide-lit"))).toBe(true)
    })

    it("then lets the player place, take back and end the turn as they like", () => {
      readOn()
      readOn()
      expect(guide().hidden).toBe(true)

      const [card] = inHand()
      card.click()
      freeSlot().click()
      expect(inHand()).not.toContain(card)
      card.click()
      expect(inHand()).toContain(card)

      endButton().click()
      expect(submit).toHaveBeenCalledOnce()
    })
  })
})

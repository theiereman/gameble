// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import sheetHtml from "../../../test/frontend_fixtures/lanes_card_sheet.html?raw"
import boardHtml from "../../../test/frontend_fixtures/lanes_board.html?raw"
import readyHtml from "../../../test/frontend_fixtures/lanes_board_ready.html?raw"
import turnHtml from "../../../test/frontend_fixtures/lanes_board_turn.html?raw"
import { forgetDraft } from "../lib/duel_lanes"
import { serverTemplate } from "../lib/server_html"
import { mount, stopMounted } from "../test/mount"
import BottomSheetController from "./bottom_sheet_controller"
import DuelLanesController from "./duel_lanes_controller"

const one = <T extends HTMLElement = HTMLElement>(selector: string) => document.querySelector<T>(selector)!
const all = <T extends HTMLElement = HTMLElement>(selector: string) =>
  Array.from(document.querySelectorAll<T>(selector))
const places = (selector: string) =>
  all(`${selector} .lanes-card`).map((card) => [
    card.style.getPropertyValue("--lane-card-rank"),
    card.style.getPropertyValue("--lane-card-count"),
  ])

const start = async (html = turnHtml) => {
  await mount(html, { "duel-lanes": DuelLanesController })
  const submit = vi.fn()
  const form = document.querySelector("form")
  if (form) form.requestSubmit = submit
  return submit
}

const card = (index: number) => one<HTMLButtonElement>(`[data-focus-key="hand:${index}"]`)
const target = (lane: number) => one<HTMLButtonElement>(`[data-focus-key="lane:${lane}"]`)
const reveal = () => one<HTMLButtonElement>(".lanes-player__reveal")
const click = (element: HTMLElement) => element.dispatchEvent(new MouseEvent("click", { bubbles: true, detail: 1 }))
const activateByKeyboard = (element: HTMLElement) => element.click()
const key = (element: Element, name: string) =>
  element.dispatchEvent(new KeyboardEvent("keydown", { key: name, bubbles: true, cancelable: true }))
const figures = () => all(".lanes-lane__figure").map((figure) => figure.textContent!.trim())
const answerWithoutResponse = (form: HTMLFormElement, target: EventTarget) =>
  target.dispatchEvent(
    new CustomEvent("turbo:submit-end", {
      detail: { formSubmission: { formElement: form }, success: false },
      bubbles: true,
    }),
  )
const notice = () => one(".lanes-score__notice").textContent
const budget = () => one(".lanes-player__budget").textContent
const laid = (lane: number) => all(`.lanes-lane[data-lane="${lane}"] .lanes-card--laid`)
const stimulusToBindClonedCards = () => Promise.resolve()
const place = async (index: number, lane: number) => {
  click(card(index))
  click(target(lane))
  await stimulusToBindClonedCards()
}

describe("laying out a turn on the server markup", () => {
  beforeEach(() => forgetDraft("TOKEN"))
  afterEach(stopMounted)

  it("places each lane card by its rank among its side's cards", async () => {
    await start(boardHtml)

    expect(places(".lanes-lane__side--mine")).toEqual([
      ["1", "1"],
      ["1", "1"],
    ])
  })

  it("places by two taps, follows the figures and moves on to the next card", async () => {
    await start()

    click(card(3))
    expect(card(3).getAttribute("aria-pressed")).toBe("true")
    expect(one(".lanes-board__targets").hidden).toBe(false)
    expect(target(1).getAttribute("aria-label")).toBe("Left lane, full")
    expect(target(1).getAttribute("aria-disabled")).toBe("true")
    expect(target(2).getAttribute("aria-label")).toBe(
      "Place Seed 3, centre lane: you 0, Hugo 0 this turn, before Hugo's cards",
    )
    expect(one('.lanes-lane[data-lane="1"] .lanes-lane__full').hidden).toBe(false)
    expect(all(".lanes-lane.is-open")).toHaveLength(2)

    click(target(2))
    await stimulusToBindClonedCards()

    expect(laid(2)).toHaveLength(1)
    expect(card(3).hidden).toBe(true)
    expect(card(3).parentElement!.classList.contains("lanes-card--empty")).toBe(true)
    expect(budget()).toBe("BUDGET 7 / 20")
    expect(figures()).toEqual(["+3", "0", "0"])
    expect(one('.lanes-lane[data-lane="2"]').getAttribute("aria-label")).toBe("Centre lane: you 0, Hugo 0 this turn")
    expect(all(".lanes-score__segment.is-stretch").length).toBeGreaterThan(0)
    expect(document.activeElement).toBe(card(4))
    expect(one(".lanes-board__targets").hidden).toBe(true)
  })

  it("does the same by keyboard, the preview following the focused lane", async () => {
    await start()

    card(4).focus()
    activateByKeyboard(card(4))
    expect(document.activeElement).toBe(target(2))
    expect(figures()[1]).toBe("0")

    key(target(2), "ArrowRight")
    expect(document.activeElement).toBe(target(3))
    expect(figures()).toEqual(["+3", "−4", "+6"])
    key(target(3), "ArrowRight")
    expect(document.activeElement).toBe(target(1))
    key(target(1), "ArrowLeft")
    activateByKeyboard(target(3))

    expect(laid(3)).toHaveLength(1)
    expect(document.activeElement).toBe(card(5))
  })

  it("deselects on Escape, focus back on the card", async () => {
    await start()

    activateByKeyboard(card(4))
    key(document.activeElement!, "Escape")

    expect(card(4).getAttribute("aria-pressed")).toBe("false")
    expect(document.activeElement).toBe(card(4))
  })

  it("takes a laid card back to its place", async () => {
    await start()
    await place(3, 2)

    click(one(".lanes-card--laid button"))

    expect(laid(2)).toHaveLength(0)
    expect(card(3).hidden).toBe(false)
    expect(budget()).toBe("BUDGET 0 / 20")
    expect(document.activeElement).toBe(card(3))
    expect(all(".is-stretch")).toHaveLength(0)
  })

  it("refuses a fourth card, and a card over the budget, with a sentence until the next action", async () => {
    await start()
    await place(3, 2)
    await place(4, 2)

    expect(card(5).classList.contains("is-over-budget")).toBe(true)
    expect(card(5).getAttribute("aria-label")).toMatch(/, over budget$/)
    await place(5, 3)
    expect(notice()).toBe("Over budget: 5 points left this turn.")
    expect(laid(3)).toHaveLength(0)

    await place(6, 2)
    expect(notice()).toBe("")
    click(card(5))
    click(target(3))
    expect(notice()).toBe("Three cards a turn: take a placed card back.")
    click(one(".lanes-card--laid button"))
    expect(notice()).toBe("")
  })

  it("keeps a full lane closed without a word", async () => {
    await start()

    await place(3, 1)

    expect(laid(1)).toHaveLength(0)
    expect(notice()).toBe("")
  })

  it("posts one placement, in the order laid, however often RÉVÉLER is pressed", async () => {
    const submit = await start()
    expect(reveal().getAttribute("aria-disabled")).toBe("true")
    click(reveal())
    expect(submit).not.toHaveBeenCalled()

    await place(4, 3)
    await place(3, 2)
    click(reveal())
    click(reveal())

    expect(submit).toHaveBeenCalledTimes(1)
    expect(all<HTMLInputElement>("form input[name^=cards]").map((input) => input.value)).toEqual(["4", "3", "3", "2"])
    expect(reveal().textContent).toBe("Sending…")
    expect(one(".lanes-board").hasAttribute("data-sending")).toBe(true)
    expect(document.activeElement).toBe(card(5))
    click(one(".lanes-card--laid button"))
    expect(all(".lanes-card--laid")).toHaveLength(2)
  })

  it("goes back to placing when the send gets no response", async () => {
    await start()
    await place(3, 2)
    click(reveal())

    answerWithoutResponse(one<HTMLFormElement>("form"), one("form"))

    expect(notice()).toBe("Could not send, try again.")
    expect(reveal().textContent).toBe("REVEAL")
    expect(reveal().hasAttribute("aria-disabled")).toBe(false)
    expect(laid(2)).toHaveLength(1)
  })

  it("opens RÉVÉLER with no card when none can be placed", async () => {
    const submit = await start(
      turnHtml.replace('data-duel-lanes-budget-value="20"', 'data-duel-lanes-budget-value="1"'),
    )

    expect(reveal().hasAttribute("aria-disabled")).toBe(false)
    expect(reveal().getAttribute("aria-describedby")).toBe("lanes-reveal-no-room")
    click(reveal())

    expect(submit).toHaveBeenCalledTimes(1)
    expect(all("form input[name^=cards]")).toHaveLength(0)
  })

  it("adds the committed cards to the figures of a ready board and keeps the hand inert", async () => {
    await start(readyHtml)

    expect(figures()).toEqual(["+3", "0", "+5"])
    click(card(5))
    expect(all(".lanes-board__targets, .is-open")).toHaveLength(0)
    expect(all(".lanes-card--committed button").map((committed) => committed.tabIndex)).toEqual([0, 0])
  })
})

describe("a pushed board", () => {
  beforeEach(() => forgetDraft("TOKEN"))
  afterEach(stopMounted)

  const push = (moveNumber: number, html = turnHtml) => {
    const stream = document.createElement("turbo-stream")
    stream.setAttribute("target", "duel-board")
    const template = serverTemplate(html.replace('data-move-number="3"', `data-move-number="${moveNumber}"`))
    stream.append(template)
    const render = vi.fn<(stream: Element) => Promise<void>>(async () => {
      one("#duel-board").replaceWith(template.content.cloneNode(true))
      await Promise.resolve()
    })
    const detail = { newStream: stream, render }
    const event = new CustomEvent("turbo:before-stream-render", { detail, bubbles: true, cancelable: true })
    document.body.dispatchEvent(event)
    return { event, render, run: () => (event.defaultPrevented ? Promise.resolve() : detail.render(stream)) }
  }

  const drag = (index: number) => {
    card(index).dispatchEvent(new MouseEvent("pointerdown", { bubbles: true, button: 0 }))
    window.dispatchEvent(new MouseEvent("pointermove", { clientX: 50, clientY: 50 }))
  }

  it("is dropped when it is not newer than the board shown", async () => {
    await start()

    expect(push(3).event.defaultPrevented).toBe(true)
    expect(push(2).event.defaultPrevented).toBe(true)
  })

  it("keeps the cards laid and the focus when the turn is the same", async () => {
    await start()
    await place(3, 2)
    card(4).focus()

    await push(4).run()

    expect(laid(2)).toHaveLength(1)
    expect(budget()).toBe("BUDGET 7 / 20")
    expect(document.activeElement).toBe(card(4))
  })

  it("forgets the cards laid once the turn moves on", async () => {
    await start()
    await place(3, 2)

    await push(4, turnHtml.replace('data-turn="2"', 'data-turn="3"')).run()

    expect(all(".lanes-card--laid")).toHaveLength(0)
  })

  it("hears the send fail after the board that posted it was replaced", async () => {
    await start()
    await place(3, 2)
    const form = one<HTMLFormElement>("form")
    click(reveal())
    await push(4).run()
    expect(reveal().textContent).toBe("Sending…")

    answerWithoutResponse(form, document.documentElement)

    expect(reveal().textContent).toBe("REVEAL")
    expect(notice()).toBe("Could not send, try again.")
  })

  it("swallows the click that follows a cancelled drag, and clears a sentence on Escape", async () => {
    await start()
    await place(3, 2)
    await place(4, 2)
    await place(5, 3)
    expect(notice()).not.toBe("")
    key(document.body, "Escape")
    expect(notice()).toBe("")

    drag(5)
    key(document.body, "Escape")
    click(card(5))

    expect(card(5).getAttribute("aria-pressed")).toBe("false")
  })

  it("follows only the pointer that started the drag", async () => {
    await start()
    drag(3)

    window.dispatchEvent(new PointerEvent("pointerup", { pointerId: 7 }))

    expect(one(".lanes-reticle").hidden).toBe(false)
  })

  it("waits for a drag of the same turn to end", async () => {
    await start()
    drag(3)

    const { render, run } = push(4)
    const done = run()
    await Promise.resolve()
    expect(render).not.toHaveBeenCalled()

    window.dispatchEvent(new MouseEvent("pointerup", { clientX: 50, clientY: 50 }))
    await done
    expect(render).toHaveBeenCalled()
  })

  it("cancels a drag when the turn has moved", async () => {
    await start()
    drag(3)

    const { render, run } = push(4, turnHtml.replace('data-turn="2"', 'data-turn="3"'))
    await run()

    expect(render).toHaveBeenCalled()
    expect(all(".lanes-card--laid")).toHaveLength(0)
  })

  it("places a dragged card in the lane it is released on, and nothing elsewhere or on Escape", async () => {
    await start()
    const lane = one('.lanes-lane[data-lane="2"]')
    lane.getBoundingClientRect = () => ({ left: 40, right: 60, top: 40, bottom: 60 }) as DOMRect
    const release = (x: number) => window.dispatchEvent(new MouseEvent("pointerup", { clientX: x, clientY: x }))

    drag(3)
    expect(one(".lanes-reticle").hidden).toBe(false)
    expect(lane.classList.contains("is-aimed")).toBe(true)
    release(500)
    expect(laid(2)).toHaveLength(0)

    drag(3)
    key(document.body, "Escape")
    release(50)
    expect(laid(2)).toHaveLength(0)

    drag(3)
    window.dispatchEvent(new Event("offline"))
    release(50)
    expect(laid(2)).toHaveLength(0)

    drag(3)
    release(50)
    expect(laid(2)).toHaveLength(1)
    expect(one(".lanes-reticle").hidden).toBe(true)
  })
})

describe("a card's details on the server markup", () => {
  beforeEach(() => forgetDraft("TOKEN"))
  afterEach(stopMounted)

  const open = async (html = boardHtml) => {
    await mount(html + sheetHtml, { "duel-lanes": DuelLanesController, "bottom-sheet": BottomSheetController })
  }
  const sheet = () => one<HTMLDialogElement>("#lanes-card-sheet")
  const opener = (key: string) => one<HTMLButtonElement>(`#duel-board [data-card-key="${key}"]`)
  const body = () => one("#lanes-card-sheet .bottom-sheet__body")
  const pushed = () => serverTemplate(boardHtml).content.querySelector("#duel-board")!
  const push = async (board: Element) => {
    one("#duel-board").replaceWith(board)
    await new Promise((resolve) => setTimeout(resolve))
  }
  const without = (key: string) => {
    const board = pushed()
    board.querySelector(`template[data-key="${key}"]`)!.remove()
    board.querySelector(`[data-card-key="${key}"]`)!.parentElement!.remove()
    return board
  }

  it("opens on a tap of a lane card or of a card of the other hand, and gives the focus back", async () => {
    await open()

    click(opener("mine:0"))
    expect(sheet().open).toBe(true)
    expect(body().textContent).toContain("DEF at the start")

    one("#lanes-card-sheet .modal__close").click()
    await new Promise((resolve) => setTimeout(resolve))
    expect(sheet().open).toBe(false)
    expect(document.activeElement).toBe(opener("mine:0"))

    const theirs = one(".lanes-opponent__card")
    activateByKeyboard(theirs)
    expect(sheet().open).toBe(true)
    expect(body().querySelectorAll(".card")).toHaveLength(1)
  })

  it("places the held card on a tapped lane card instead", async () => {
    await open(turnHtml)

    click(card(3))
    click(one<HTMLButtonElement>('.lanes-lane[data-lane="2"] [data-card-key^="theirs:"]'))
    await stimulusToBindClonedCards()

    expect(sheet().open).toBe(false)
    expect(laid(2)).toHaveLength(1)
  })

  it("stays open over a pushed board that still holds the card", async () => {
    await open()
    click(opener("mine:0"))

    await push(pushed())

    expect(sheet().open).toBe(true)
    sheet().close()
    await new Promise((resolve) => setTimeout(resolve))
    expect(document.activeElement).toBe(opener("mine:0"))
  })

  it("closes when a pushed board no longer holds the card, focus landing on the board", async () => {
    await open()
    click(opener("mine:0"))

    await push(without("mine:0"))

    expect(sheet().open).toBe(false)
    expect(document.activeElement).not.toBe(document.body)
    expect(one("#duel-board").contains(document.activeElement)).toBe(true)
  })

  it("moves one tab stop a side with the arrows", async () => {
    await open(turnHtml)
    const side = all<HTMLButtonElement>('.lanes-lane[data-lane="1"] .lanes-lane__side--mine button')

    side[0].focus()
    key(side[0], "ArrowRight")

    expect(document.activeElement).toBe(side[1])
    expect(side.map((button) => button.tabIndex)).toEqual([-1, 0, -1])
  })
})

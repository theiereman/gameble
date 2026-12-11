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
const budget = () => one(".lanes-player__budget [data-budget-shown]").textContent
const laid = (lane: number) => all(`.lanes-lane[data-lane="${lane}"] .lanes-card--laid`)
const laidCard = (index: number) => one<HTMLButtonElement>(`[data-focus-key="laid:${index}"]`)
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

  it("places by two taps, follows the figures and moves the focus to the card laid", async () => {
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
    expect(document.activeElement).toBe(laidCard(3))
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
    expect(document.activeElement).toBe(laidCard(4))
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
    expect(document.activeElement).toBe(laidCard(3))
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

  const answerWith = (status: number, redirected: boolean) => {
    const form = one<HTMLFormElement>("form")
    const fetchResponse = { succeeded: status < 400, redirected }
    const received = new CustomEvent("turbo:before-fetch-response", {
      detail: { fetchResponse },
      bubbles: true,
      cancelable: true,
    })
    form.dispatchEvent(received)
    form.dispatchEvent(
      new CustomEvent("turbo:submit-end", {
        detail: { formSubmission: { formElement: form }, success: status < 400, fetchResponse },
        bubbles: true,
      }),
    )
    return received
  }

  it("keeps the board and says so when the send is answered by an error", async () => {
    await start()
    await place(3, 2)
    click(reveal())

    const received = answerWith(500, false)

    expect(received.defaultPrevented).toBe(true)
    expect(notice()).toBe("Could not send, try again.")
    expect(reveal().hasAttribute("aria-disabled")).toBe(false)
    expect(laid(2)).toHaveLength(1)
  })

  it("leaves a redirected refusal to Turbo and its flash", async () => {
    await start()
    await place(3, 2)
    click(reveal())

    const received = answerWith(200, true)

    expect(received.defaultPrevented).toBe(false)
    expect(notice()).toBe("")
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
    for (const lane of all(".lanes-lane")) {
      const stops = Array.from(lane.querySelectorAll<HTMLButtonElement>(".lanes-card__button"))
      expect(stops.filter((stop) => stop.tabIndex === 0)).toHaveLength(Math.min(stops.length, 1))
    }
  })
})

describe("the turn clock at 0", () => {
  beforeEach(() => forgetDraft("TOKEN"))
  afterEach(stopMounted)

  const timeUp = () =>
    one(".lanes-board__header").dispatchEvent(new CustomEvent("duel-lanes-clock:expired", { bubbles: true }))

  it("sends what is laid out once, as RÉVÉLER would, the selection dropped", async () => {
    const submit = await start()
    await place(3, 2)
    click(card(4))

    timeUp()
    timeUp()

    expect(submit).toHaveBeenCalledTimes(1)
    expect(all<HTMLInputElement>("form input[name^=cards]").map((input) => input.value)).toEqual(["3", "2"])
    expect(card(4).getAttribute("aria-pressed")).toBe("false")
    expect(one(".lanes-board__targets").hidden).toBe(true)
  })

  it("drops a drag and a selection and sends nothing when nothing is laid out", async () => {
    const submit = await start()
    card(3).dispatchEvent(new MouseEvent("pointerdown", { bubbles: true, button: 0 }))
    window.dispatchEvent(new MouseEvent("pointermove", { clientX: 50, clientY: 50 }))

    timeUp()

    expect(one(".lanes-reticle").hidden).toBe(true)
    expect(card(3).getAttribute("aria-pressed")).toBe("false")
    expect(submit).not.toHaveBeenCalled()
  })

  it("drops a drag when the connection is lost", async () => {
    await start()
    card(3).dispatchEvent(new MouseEvent("pointerdown", { bubbles: true, button: 0 }))
    window.dispatchEvent(new MouseEvent("pointermove", { clientX: 50, clientY: 50 }))

    window.dispatchEvent(new CustomEvent("duel-lanes-link:lost"))

    expect(one(".lanes-reticle").hidden).toBe(true)
  })

  it("sends nothing on a board already confirmed", async () => {
    const submit = await start(readyHtml)

    timeUp()

    expect(submit).not.toHaveBeenCalled()
  })

  it("hides the empty-turn warning once a card is laid out", async () => {
    await start(
      turnHtml.replace(
        '<div class="lanes-score__link"',
        '<p class="lanes-score__warning" data-duel-lanes-target="warning">Empty turn</p><div class="lanes-score__link"',
      ),
    )
    expect(one(".lanes-score__warning").hidden).toBe(false)

    await place(3, 2)

    expect(one(".lanes-score__warning").hidden).toBe(true)
    click(one(".lanes-card--laid button"))
    expect(one(".lanes-score__warning").hidden).toBe(false)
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

describe("dragging a placed card on the server markup", () => {
  beforeEach(() => forgetDraft("TOKEN"))
  afterEach(stopMounted)

  const boxed = (element: Element, left: number) => {
    element.getBoundingClientRect = () => ({ left, right: left + 20, top: 0, bottom: 20 }) as DOMRect
  }
  const hand = () => one(".lanes-player__hand")
  const wrapper = () => one(".lanes-card--laid")
  const pointer = (on: EventTarget, type: string, x = 0) =>
    on.dispatchEvent(new MouseEvent(type, { bubbles: true, button: 0, clientX: x, clientY: 10 }))
  const dragTo = (element: Element, x: number) => {
    pointer(element, "pointerdown")
    pointer(window, "pointermove", x)
  }

  const laidOut = async () => {
    await start()
    await place(3, 2)
    boxed(hand(), 100)
    boxed(one('.lanes-lane[data-lane="2"]'), 200)
    boxed(one('.lanes-lane[data-lane="3"]'), 300)
  }

  it("follows the pointer, offers the hand, and takes the card back when released on it", async () => {
    await laidOut()

    dragTo(laidCard(3), 110)
    expect(wrapper().style.getPropertyValue("--drag-x")).toBe("110px")
    expect(hand().classList.contains("is-drop")).toBe(true)
    expect(hand().classList.contains("is-aimed")).toBe(true)
    pointer(window, "pointerup", 110)

    expect(laid(2)).toHaveLength(0)
    expect(card(3).hidden).toBe(false)
    expect(hand().classList.contains("is-drop")).toBe(false)
    expect(budget()).toBe("BUDGET 0 / 20")
  })

  it("moves the card to the lane it is released on", async () => {
    await laidOut()

    dragTo(laidCard(3), 310)
    expect(one('.lanes-lane[data-lane="3"]').classList.contains("is-aimed")).toBe(true)
    pointer(window, "pointerup", 310)
    await stimulusToBindClonedCards()

    expect(laid(2)).toHaveLength(0)
    expect(laid(3)).toHaveLength(1)
    expect(all(".lanes-lane.is-aimed")).toHaveLength(0)
  })

  it("puts the card back when released elsewhere or on Escape, without taking it back by the click", async () => {
    await laidOut()

    dragTo(laidCard(3), 500)
    pointer(window, "pointerup", 500)
    click(laidCard(3))
    expect(laid(2)).toHaveLength(1)
    expect(wrapper().style.getPropertyValue("--drag-x")).toBe("")

    await new Promise((resolve) => setTimeout(resolve))
    dragTo(laidCard(3), 110)
    key(document.body, "Escape")
    pointer(window, "pointerup", 110)
    click(laidCard(3))
    expect(laid(2)).toHaveLength(1)
    expect(hand().classList.contains("is-drop")).toBe(false)
  })

  it("drags the last card of a side from the tap that covers it on a phone", async () => {
    await laidOut()

    dragTo(one('.lanes-lane[data-lane="2"] .lanes-lane__tap--mine'), 110)
    pointer(window, "pointerup", 110)

    expect(laid(2)).toHaveLength(0)
  })

  it("leaves the card where it is once the turn is sent or being staged", async () => {
    await laidOut()
    one("#duel-board").setAttribute("data-staging", "")
    dragTo(laidCard(3), 110)
    expect(hand().classList.contains("is-drop")).toBe(false)

    one("#duel-board").removeAttribute("data-staging")
    click(reveal())
    dragTo(laidCard(3), 110)
    expect(hand().classList.contains("is-drop")).toBe(false)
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

  it("moves one tab stop a lane with the arrows, across both sides", async () => {
    await open(turnHtml)
    const cards = all<HTMLButtonElement>('.lanes-lane[data-lane="1"] .lanes-card__button')

    cards[0].focus()
    key(cards[0], "ArrowRight")

    expect(document.activeElement).toBe(cards[1])
    expect(cards.map((button) => button.tabIndex)).toEqual(cards.map((_, index) => (index === 1 ? 0 : -1)))
    expect(cards.length).toBeGreaterThan(1)
  })

  const side = (lane: number, whose: "mine" | "theirs") =>
    one<HTMLButtonElement>(`.lanes-lane[data-lane="${lane}"] .lanes-lane__tap--${whose}`)

  it("lists every card of a side in one sheet for a tap on the side", async () => {
    await open(turnHtml)
    const cards = all('.lanes-lane[data-lane="1"] .lanes-lane__side--mine .lanes-card')

    click(side(1, "mine"))

    expect(sheet().open).toBe(true)
    expect(body().querySelectorAll(".lanes-details")).toHaveLength(cards.length)
  })

  it("takes the last card laid on a side back by a tap on it", async () => {
    await open(turnHtml)
    click(card(3))
    click(target(2))
    await stimulusToBindClonedCards()

    click(side(2, "mine"))

    expect(sheet().open).toBe(false)
    expect(laid(2)).toHaveLength(0)
  })

  it("opens the journal under its own title, and the draw pile under its own", async () => {
    await open(turnHtml)
    const title = () => one("#lanes-card-sheet .modal__title").textContent

    click(one('[data-card-key="journal"]'))
    expect(title()).toBe("LOG")
    sheet().close()

    click(one(".lanes-player__pile-open"))
    expect(title()).toBe("Draw pile")
    expect(body().querySelectorAll(".lanes-player__drawn").length).toBeGreaterThan(0)
  })
})

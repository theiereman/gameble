import { beforeEach, describe, expect, it, vi } from "vitest"
import counterBoard from "../../../test/frontend_fixtures/trade_board_counter.html?raw"
import draftBoard from "../../../test/frontend_fixtures/trade_board_draft.html?raw"
import prefilledBoard from "../../../test/frontend_fixtures/trade_board_prefilled.html?raw"
import receivedBoard from "../../../test/frontend_fixtures/trade_board_received.html?raw"
import { DRAFT_PREFIX } from "../lib/trade_board_draft"
import { fakeFetch } from "../test/fake_fetch"
import { useFakeTimers } from "../test/fake_timers"
import { mount } from "../test/mount"
import { intersect } from "../test/polyfills"
import TradeBoardController from "./trade_board_controller"
import TradeBoardPickerController from "./trade_board_picker_controller"
import TradeBoardSendController from "./trade_board_send_controller"
import TradeBoardSideController from "./trade_board_side_controller"

const CONTROLLERS = {
  "trade-board": TradeBoardController,
  "trade-board-side": TradeBoardSideController,
  "trade-board-picker": TradeBoardPickerController,
  "trade-board-send": TradeBoardSendController,
}

const mountBoard = async (html: string) => {
  const application = await mount(html, CONTROLLERS)
  await settle()
  return application
}

// Stimulus connects the outlets in a later microtask than the controllers.
const settle = async () => {
  for (let turn = 0; turn < 5; turn++) await Promise.resolve()
}

const draftStorageKey = (html?: string) =>
  `${DRAFT_PREFIX}${html ? /data-trade-board-draft-key-value="([^"]+)"/.exec(html)![1] : board().dataset.tradeBoardDraftKeyValue}`

const board = () => document.querySelector<HTMLElement>("#trade-board")!
const side = (name: "own" | "friend") => document.querySelector<HTMLElement>(`.trade-side--${name}[data-controller]`)!
const picker = () => document.querySelector<HTMLDialogElement>("dialog#trade-picker")!
const lines = (name: "own" | "friend") =>
  Array.from(side(name).querySelectorAll<HTMLElement>("li[data-key]")).map((line) => line.dataset.key)
const picks = () =>
  Array.from(picker().querySelectorAll<HTMLElement>(".trade-pick__toggle"))
    .filter((toggle) => !toggle.closest("template"))
    .map((toggle) => toggle.getAttribute("aria-label") ?? "")
const pick = (title: string) =>
  Array.from(picker().querySelectorAll<HTMLButtonElement>(".trade-pick__toggle")).find((toggle) =>
    toggle.getAttribute("aria-label")?.startsWith(`${title},`),
  )!

// The same board with a larger collection on a side, as the server sends it: one row per card in the index.
function withCollection(html: string, name: "own" | "friend", count: number): string {
  return html.replace(
    new RegExp(`(data-side="${name}">)(\\[.*?\\])(</script>)`),
    (_, before: string, json: string, after: string) => {
      const held = JSON.parse(json) as unknown[][]
      const [first] = held
      const rows = Array.from({ length: count }, (_, at) => {
        const row = [...first]
        row[0] = `seed-${at + 1}--s1`
        row[1] = `Seed ${at + 1}`
        row[10] = `Seed ${at + 1}, 1 copy`
        return row
      })
      return `${before}${JSON.stringify([...rows, ...held])}${after}`
    },
  )
}

async function openPicker(name: "own" | "friend") {
  side(name).querySelector<HTMLButtonElement>(".trade-add")!.click()
  await settle()
}

async function click(element: Element) {
  ;(element as HTMLElement).click()
  await settle()
}

async function typeInSearch(text: string) {
  const search = picker().querySelector<HTMLInputElement>("#trade-picker-search")!
  search.value = text
  search.dispatchEvent(new Event("input", { bubbles: true }))
  vi.advanceTimersByTime(300)
  await settle()
}

const place = () => click(picker().querySelector('[data-action="trade-board-picker#place"]')!)

const stepperValue = (name: "own" | "friend", key: string) =>
  side(name).querySelector(`li[data-key="${key}"] .stepper`)?.getAttribute("aria-valuenow")

describe("the counter board", () => {
  beforeEach(async () => {
    useFakeTimers()
    fakeFetch({
      "GET /en/trades/faces": { body: JSON.stringify({ faces: {} }), headers: { "Content-Type": "application/json" } },
    })
    await mountBoard(counterBoard)
  })

  it("shows the received lines on both sides, held back from a live refresh while it is edited", () => {
    expect(lines("own")).toEqual(["portal--s1"])
    expect(lines("friend")).toEqual(["blue-depths--s1"])
    expect(stepperValue("own", "portal--s1")).toBe("2")
    expect(board().hasAttribute("data-live-refresh-hold")).toBe(true)
  })

  it("draws the picker from the side's whole collection, marking the cards already placed", async () => {
    await openPicker("own")

    expect(picker().open).toBe(true)
    expect(picks()).toEqual(["Tin Soldier, 1 copy", "Portal, 3 copies"])
    expect(pick("Portal").getAttribute("aria-pressed")).toBe("true")
    expect(pick("Tin Soldier").getAttribute("aria-pressed")).toBe("false")
  })

  it("places a picked card on the side, with no stepper for a single copy, and the form carries it", async () => {
    await openPicker("own")
    await click(pick("Tin Soldier"))
    await place()

    expect(lines("own")).toEqual(["portal--s1", "tin-soldier--s1"])
    expect(side("own").querySelector('li[data-key="tin-soldier--s1"] .stepper')).toBeNull()
    const field = side("own").querySelector<HTMLInputElement>('input[name="give[tin-soldier--s1]"]')
    expect(field?.value).toBe("1")
    expect(picker().open).toBe(false)
  })

  it("takes a card back out with its remove button", async () => {
    const remove = side("friend").querySelector<HTMLElement>('li[data-key="blue-depths--s1"] .trade-card__remove')
    expect(remove?.getAttribute("aria-label")).toBe("Remove Blue Depths")

    await click(remove!)

    expect(lines("friend")).toEqual([])
    expect(document.querySelector("#trade-send-reason")?.hasAttribute("hidden")).toBe(false)
  })

  it("asks the server for the faces of the cards it draws, once, and shows them on the placed line", async () => {
    const { calls } = fakeFetch({
      "GET /en/trades/faces": {
        body: JSON.stringify({
          faces: { "tin-soldier--s1": '<span class="card" data-face="tin-soldier">Tin Soldier</span>' },
        }),
        headers: { "Content-Type": "application/json" },
      },
    })
    await openPicker("own")
    await settle()

    await click(pick("Tin Soldier"))
    await place()
    await settle()

    const asked = calls.map((call) => new URL(call.url).searchParams.getAll("keys[]"))
    expect(asked.flat().filter((key) => key === "tin-soldier--s1")).toHaveLength(1)
    expect(side("own").querySelector('li[data-key="tin-soldier--s1"] [data-face="tin-soldier"]')).not.toBeNull()
    expect(side("own").querySelector('li[data-key="tin-soldier--s1"] .trade-card__face--pending')).toBeNull()
  })

  it("keeps the focus where the keyboard was: in the picker, back on the add button, and on the next line", async () => {
    const press = (element: Element, key: string) =>
      element.dispatchEvent(new KeyboardEvent("keydown", { key, bubbles: true, cancelable: true }))
    const add = () => side("own").querySelector<HTMLButtonElement>(".trade-add")!

    await openPicker("own")
    expect(document.activeElement).toBe(pick("Portal"))
    press(pick("Portal"), "ArrowLeft")
    await settle()
    expect(document.activeElement).toBe(pick("Tin Soldier"))

    await click(pick("Tin Soldier"))
    await place()
    expect(document.activeElement).toBe(add())

    await openPicker("own")
    picker().close()
    await settle()
    expect(document.activeElement).toBe(add())

    await click(side("own").querySelector('li[data-key="portal--s1"] .trade-card__remove')!)
    expect(document.activeElement?.getAttribute("aria-label")).toBe("Remove Tin Soldier")
  })

  it("changes a picked card's copies with the arrow keys of its stepper", async () => {
    await openPicker("own")
    const spinner = pick("Portal").closest("li")!.querySelector<HTMLElement>("[role=spinbutton]")!

    spinner.dispatchEvent(new KeyboardEvent("keydown", { key: "ArrowUp", bubbles: true, cancelable: true }))
    await settle()

    expect(spinner.getAttribute("aria-valuenow")).toBe("3")
  })

  it("filters the picker by title without touching the selection, and clears", async () => {
    await openPicker("own")
    await click(pick("Tin Soldier"))

    await typeInSearch("port")
    expect(picks()).toEqual(["Portal, 3 copies"])

    await typeInSearch("")
    expect(picks()).toEqual(["Tin Soldier, 1 copy", "Portal, 3 copies"])
    expect(pick("Tin Soldier").getAttribute("aria-pressed")).toBe("true")
  })

  it("filters the picker by rarity and counts the chips on its pastille", async () => {
    await openPicker("own")
    const epic = picker().querySelector<HTMLInputElement>(
      'input[data-trade-board-picker-target="rarity"][value="epic"]',
    )!
    epic.checked = true
    epic.dispatchEvent(new Event("change", { bubbles: true }))
    await settle()

    expect(picks()).toEqual(["Portal, 3 copies"])
    expect(picker().querySelector('[data-trade-board-picker-target="chipCount"]')?.textContent).toBe("1")

    await click(picker().querySelector('[data-trade-board-picker-target="clear"]')!)
    expect(picks()).toHaveLength(2)
  })

  it("keeps what was kept as a draft in the browser, and forgets it once the board is back to the received terms", async () => {
    await openPicker("own")
    await click(pick("Tin Soldier"))
    await place()

    expect(JSON.parse(window.localStorage.getItem(draftStorageKey())!).give).toContainEqual({
      key: "tin-soldier--s1",
      quantity: 1,
    })

    await click(side("own").querySelector('li[data-key="tin-soldier--s1"] .trade-card__remove')!)
    expect(window.localStorage.getItem(draftStorageKey())).toBeNull()
  })

  it("rebuilds from the markup a live refresh brought, keeping the picker's typed filter", async () => {
    await openPicker("own")
    await typeInSearch("gold")
    expect(picks()).toEqual([])

    const index = document.querySelector<HTMLElement>('script[data-trade-board-target="index"][data-side="own"]')!
    const rows: unknown[][] = JSON.parse(index.textContent!)
    const crown = [...rows[0]]
    crown[0] = "golden-crown--s1"
    crown[1] = "Golden Crown"
    crown[10] = "Golden Crown, 1 copy"
    index.textContent = JSON.stringify([...rows, crown])
    document.dispatchEvent(new Event("turbo:morph"))
    await settle()
    expect(picker().open).toBe(false)

    await openPicker("own")
    expect(picks()).toEqual(["Golden Crown, 1 copy"])
    expect(picker().querySelector<HTMLInputElement>("#trade-picker-search")?.value).toBe("gold")
  })
})

describe("the picker of a large collection", () => {
  beforeEach(() => {
    useFakeTimers()
  })

  it("draws it a page at a time without asking the server again, and keeps the line of a card far down", async () => {
    const { calls } = fakeFetch({ "GET /en/trades/faces": { body: JSON.stringify({ faces: {} }) } })
    await mountBoard(withCollection(counterBoard, "own", 78))
    expect(lines("own")).toEqual(["portal--s1"])

    await openPicker("own")
    expect(picks()).toHaveLength(36)
    const before = calls.length

    intersect(picker().querySelector('[data-trade-board-picker-target="more"]')!, true)
    await settle()
    expect(picks()).toHaveLength(72)

    intersect(picker().querySelector('[data-trade-board-picker-target="more"]')!, true)
    await settle()
    expect(picks()).toHaveLength(80)
    const pageRequests = calls.slice(before).filter((call) => !new URL(call.url).pathname.endsWith("/trades/faces"))
    expect(pageRequests).toEqual([])
  })

  it("keeps a suggested line whose card lies far down the friend's collection", async () => {
    fakeFetch({ "GET /en/trades/faces": { body: JSON.stringify({ faces: {} }) } })

    await mountBoard(withCollection(prefilledBoard, "friend", 80))

    expect(lines("friend")).toEqual(["blue-depths--s1", "green-hills--s1"])
    expect(document.querySelector("#trade-send-reason")?.hasAttribute("hidden")).toBe(true)
  })

  it("refuses a fifth card and says why, until one is taken off", async () => {
    fakeFetch({ "GET /en/trades/faces": { body: JSON.stringify({ faces: {} }) } })
    await mountBoard(withCollection(draftBoard, "own", 6))
    await openPicker("own")

    for (const at of [1, 2, 3, 4, 5]) await click(pick(`Seed ${at}`))

    expect(picker().querySelector('[data-trade-board-picker-target="count"]')?.textContent).toContain("4 cards")
    expect(picker().querySelector('[data-trade-board-picker-target="refusal"]')?.hasAttribute("hidden")).toBe(false)
    expect(pick("Seed 5").getAttribute("aria-pressed")).toBe("false")

    await click(pick("Seed 1"))
    await click(pick("Seed 5"))
    expect(pick("Seed 5").getAttribute("aria-pressed")).toBe("true")
  })
})

describe("the board of a draft", () => {
  beforeEach(() => {
    useFakeTimers()
    fakeFetch({ "GET /en/trades/faces": { body: JSON.stringify({ faces: {} }) } })
  })

  it("starts empty, with sending refused", async () => {
    await mountBoard(draftBoard)

    expect(lines("own")).toEqual([])
    expect(lines("friend")).toEqual([])
    expect(document.querySelector("#trade-send-reason")?.hasAttribute("hidden")).toBe(false)
  })

  it("comes back from a draft kept in the browser, with its title, its maximum and its copies held to what is owned", async () => {
    window.localStorage.setItem(
      draftStorageKey(draftBoard),
      JSON.stringify({ give: [{ key: "portal--s1", quantity: 9 }], take: [{ key: "blue-depths--s1", quantity: 1 }] }),
    )

    await mountBoard(draftBoard)

    expect(lines("own")).toEqual(["portal--s1"])
    expect(lines("friend")).toEqual(["blue-depths--s1"])
    expect(side("own").querySelector('li[data-key="portal--s1"] .stepper')?.getAttribute("aria-valuemax")).toBe("3")
    expect(stepperValue("own", "portal--s1")).toBe("3")
    expect(side("own").querySelector('li[data-key="portal--s1"] .trade-card__remove')?.getAttribute("aria-label")).toBe(
      "Remove Portal",
    )
  })

  it("forgets the draft when it is abandoned", async () => {
    window.localStorage.setItem(
      draftStorageKey(draftBoard),
      JSON.stringify({ give: [{ key: "portal--s1", quantity: 1 }] }),
    )
    await mountBoard(draftBoard)
    const abandon = document.querySelector<HTMLElement>('[data-action*="trade-board#abandon"]')!

    abandon.dispatchEvent(new Event("click", { bubbles: true, cancelable: true }))

    expect(window.localStorage.getItem(draftStorageKey())).toBeNull()
  })
})

describe("the board of a suggestion", () => {
  beforeEach(() => {
    useFakeTimers()
    fakeFetch({ "GET /en/trades/faces": { body: JSON.stringify({ faces: {} }) } })
    window.history.replaceState({}, "", "/en/trades/new?friend=TOKEN&take[]=blue-depths--s1&take[]=green-hills--s1")
  })

  it("opens on the friend's cards, focuses its heading and writes nothing", async () => {
    await mountBoard(prefilledBoard)

    expect(lines("friend")).toEqual(["blue-depths--s1", "green-hills--s1"])
    expect(document.activeElement?.id).toBe("trade-board-heading")
    expect(window.localStorage.length).toBe(0)
  })

  it("narrows the picker to the cards of a goal, its pastille counting the chip", async () => {
    await mountBoard(prefilledBoard)
    await openPicker("own")
    expect(picks()).toHaveLength(2)

    const goal = picker().querySelector<HTMLInputElement>(
      'input[data-trade-board-picker-target="goal"][data-for="own"]',
    )!
    goal.checked = true
    goal.dispatchEvent(new Event("change", { bubbles: true }))
    await settle()

    expect(picks()).toEqual(["Tin Soldier, 1 copy, goal 1: Objectif 1"])
    expect(picker().querySelector('[data-trade-board-picker-target="chipCount"]')?.textContent).toBe("1")
  })

  it("keeps what was sent as the stored draft, at the plain address, when the player sends it unchanged", async () => {
    await mountBoard(prefilledBoard)

    document.querySelector("#trade-draft-form")!.dispatchEvent(new Event("submit", { bubbles: true, cancelable: true }))

    expect(window.location.search).toBe("?friend=TOKEN")
    expect(JSON.parse(window.localStorage.getItem(draftStorageKey())!).take).toHaveLength(2)
  })

  it("writes nothing when the suggestion is abandoned", async () => {
    await mountBoard(prefilledBoard)

    document
      .querySelector('[data-action*="trade-board#abandon"]')!
      .dispatchEvent(new Event("click", { bubbles: true, cancelable: true }))

    expect(window.localStorage.length).toBe(0)
  })

  it("adopts the board at the plain address and keeps it as the draft on the first change", async () => {
    await mountBoard(prefilledBoard)

    await click(side("friend").querySelector('li[data-key="blue-depths--s1"] .trade-card__remove')!)

    expect(window.location.search).toBe("?friend=TOKEN")
    expect(lines("friend")).toEqual(["green-hills--s1"])
    expect(JSON.parse(window.localStorage.getItem(draftStorageKey())!).take).toEqual([
      { key: "green-hills--s1", quantity: 1 },
    ])
  })
})

describe("a board a live refresh turns to the player's turn", () => {
  beforeEach(() => {
    useFakeTimers()
    fakeFetch({ "GET /en/trades/faces": { body: JSON.stringify({ faces: {} }) } })
  })

  it("counters the friend's terms in place, then discards the changes after asking", async () => {
    await mountBoard(receivedBoard)
    expect(board().hasAttribute("data-editing")).toBe(false)
    expect(board().hasAttribute("data-live-refresh-hold")).toBe(false)

    await click(document.querySelector('[data-trade-board-target="editButton"] a')!)

    expect(board().hasAttribute("data-editing")).toBe(true)
    expect(window.location.pathname).toMatch(/\/counter$/)
    expect(lines("own")).toEqual(["portal--s1"])
    expect(board().hasAttribute("data-live-refresh-hold")).toBe(true)

    await click(side("own").querySelector('li[data-key="portal--s1"] .stepper__button--more')!)
    expect(stepperValue("own", "portal--s1")).toBe("3")

    await click(document.querySelector('[data-action="click->trade-board#undo"] a')!)
    expect(document.querySelector<HTMLDialogElement>("#trade-undo-dialog")?.open).toBe(true)

    await click(document.querySelector('[data-action="trade-board#restore"]')!)

    expect(document.querySelector<HTMLDialogElement>("#trade-undo-dialog")?.open).toBe(false)
    expect(board().hasAttribute("data-editing")).toBe(false)
    expect(window.location.pathname).not.toMatch(/\/counter$/)
    expect(stepperValue("own", "portal--s1")).toBe("2")
    expect(board().hasAttribute("data-live-refresh-hold")).toBe(false)
  })
})

// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import { serverTemplate } from "./server_html"
import { cardFrom, drawPick, indexFrom, lineFrom, priceNode, type IndexedCard } from "./trade_board_markup"

const ROW = [
  "portal--s1",
  "Portal",
  "epic",
  "puzzle",
  "theme:puzzle  token1",
  3,
  1,
  2,
  4,
  5,
  "Portal, 3 copies",
  "Reserved ×1",
  "2 available",
  ["8,100", "8,100 PiCoins"],
  ["In: Old guard", "deck-removal-portal--s1", "Remove Portal from decks"],
]

const PORTAL: IndexedCard = {
  key: "portal--s1",
  title: "Portal",
  rarity: "epic",
  genre: "puzzle",
  goals: ["theme:puzzle", "token1"],
  owned: 3,
  reserved: 1,
  max: 2,
  copies: 4,
  otherCopies: 5,
  label: "Portal, 3 copies",
  tag: "Reserved ×1",
  available: "2 available",
  price: ["8,100", "8,100 PiCoins"],
  decks: ["In: Old guard", "deck-removal-portal--s1", "Remove Portal from decks"],
}

const PICK = serverTemplate(`
  <li class="trade-pick">
    <div class="trade-pick__card">
      <div class="trade-pick__face trade-pick__face--pending" aria-hidden="true"></div>
      <span class="trade-pick__owned" aria-hidden="true"></span>
      <span class="trade-card__reserved trade-pick__reserved" aria-hidden="true"></span>
      <button type="button" class="trade-pick__toggle" tabindex="-1" aria-pressed="false"></button>
    </div>
    <div class="trade-pick__foot">
      <span class="trade-pick__price" aria-hidden="true"></span>
      <span class="trade-pick__available"></span>
      <div class="deck-holding trade-pick__decks">
        <span class="deck-holding__names"></span>
        <button type="button" data-controller="dialog-opener" data-dialog-opener-dialog-value="deck-removal-" aria-label="Remove  from decks">Remove from decks</button>
      </div>
    </div>
  </li>
`)

const PRICES = [
  serverTemplate(
    `<span class="average-price"><span class="picoin-amount" role="img" aria-label="0 PiCoins"><span class="picoin-amount__figure">0</span></span></span>`,
  ),
  serverTemplate(`<span class="average-price average-price--none">No sale</span>`),
]
PRICES[0].dataset.sale = "priced"
PRICES[1].dataset.sale = "none"

describe("cardFrom", () => {
  it("reads an index row in its order", () => {
    expect(cardFrom(ROW)).toEqual(PORTAL)
  })

  it("falls back to empty words, the common tier, zeros, no price and no deck", () => {
    expect(cardFrom(["tin--s1", null, null, null, null, "many"])).toEqual({
      key: "tin--s1",
      title: "",
      rarity: "common",
      genre: "",
      goals: [],
      owned: 0,
      reserved: 0,
      max: 0,
      copies: 0,
      otherCopies: 0,
      label: "",
      tag: "",
      available: "",
      price: null,
      decks: null,
    })
  })

  it("reads an empty price as no sale", () => {
    expect(cardFrom([...ROW.slice(0, 13), []])!.price).toEqual([])
  })

  it("skips a row without a key", () => {
    expect(cardFrom(["", "Portal"])).toBeNull()
    expect(cardFrom({ key: "portal--s1" })).toBeNull()
  })
})

describe("indexFrom", () => {
  it("reads every row of a side, nothing from a broken or missing index", () => {
    expect(indexFrom(JSON.stringify([ROW, ["", "x"], 3])).map((card) => card.key)).toEqual(["portal--s1"])
    expect(indexFrom("[")).toEqual([])
    expect(indexFrom("{}")).toEqual([])
    expect(indexFrom(undefined)).toEqual([])
  })
})

describe("lineFrom", () => {
  it("reads a line's key and quantity, none as an empty key and zero", () => {
    expect(lineFrom({ key: "portal--s1", quantity: "2" })).toEqual({ key: "portal--s1", quantity: 2 })
    expect(lineFrom({})).toEqual({ key: "", quantity: 0 })
  })
})

describe("priceNode", () => {
  it("fills the priced template with the row's figure and words, or clones the no-sale one", () => {
    const priced = priceNode(PRICES, ["8,100", "8,100 PiCoins"])!
    expect(priced.querySelector(".picoin-amount__figure")!.textContent).toBe("8,100")
    expect(priced.querySelector(".picoin-amount")!.getAttribute("aria-label")).toBe("8,100 PiCoins")
    expect(priceNode(PRICES, [])!.textContent).toBe("No sale")
    expect(priceNode(PRICES, null)).toBeNull()
    expect(priceNode([], ["8,100", "8,100 PiCoins"])).toBeNull()
  })
})

describe("drawPick", () => {
  it("fills the item's texts and attributes from the card", () => {
    const price = priceNode(PRICES, PORTAL.price)
    const item = drawPick(PICK, "own", PORTAL, price)!

    expect([item.dataset.side, item.dataset.key]).toEqual(["own", "portal--s1"])
    expect(item.querySelector(".trade-pick__card--unavailable")).toBeNull()
    expect(item.querySelector(".trade-pick__owned")!.textContent).toBe("×3")
    expect(item.querySelector(".trade-pick__reserved")!.textContent).toBe("Reserved ×1")
    expect(item.querySelector(".trade-pick__toggle")!.getAttribute("aria-label")).toBe("Portal, 3 copies")
    expect(item.querySelector(".trade-pick__price .picoin-amount__figure")!.textContent).toBe("8,100")
    expect(item.querySelector(".trade-pick__available")!.textContent).toBe("2 available")
    expect(item.querySelector(".deck-holding__names")!.textContent).toBe("In: Old guard")
    const opener = item.querySelector("[data-controller=dialog-opener]")!
    expect(opener.getAttribute("data-dialog-opener-dialog-value")).toBe("deck-removal-portal--s1")
    expect(opener.getAttribute("aria-label")).toBe("Remove Portal from decks")
  })

  it("drops the tag, the price and the deck block a card does not have, and marks one with none to give", () => {
    const item = drawPick(PICK, "friend", { ...PORTAL, max: 0, tag: "", price: null, decks: null }, null)!

    expect(item.dataset.side).toBe("friend")
    expect(item.querySelector(".trade-pick__card--unavailable")).not.toBeNull()
    expect(item.querySelector(".trade-pick__reserved")).toBeNull()
    expect(item.querySelector(".trade-pick__price")).toBeNull()
    expect(item.querySelector(".deck-holding")).toBeNull()
    expect(item.querySelector(".trade-pick__face--pending")).not.toBeNull()
  })

  it("draws a fresh item each time, leaving the template untouched", () => {
    const first = drawPick(PICK, "own", PORTAL, null)!
    expect(drawPick(PICK, "own", PORTAL, null)).not.toBe(first)
    expect(PICK.content.querySelector(".trade-pick")!.hasAttribute("data-key")).toBe(false)
  })
})

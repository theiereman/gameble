import { describe, expect, it } from "vitest"
import { figured, setStart, start, validate, type Edition, type ListingState } from "./listing_form"
import {
  fieldsViewOf,
  gridViewOf,
  refusalText,
  slotOfferHref,
  statusOf,
  stepText,
  summaryViewOf,
  type Forms,
  type ListingStrings,
} from "./listing_form_view"

const strings: ListingStrings = {
  amount: "%{amount} PiCoins",
  invalidPrice: "Enter a whole number of PiCoins, above zero.",
  minimumHint: "At least %{amount} for a %{rarity}",
  minimumRefusal: "At least %{amount} for a %{rarity}.",
  opening: "With these orders, the auction starts at %{amount}, led by a buy order.",
  orderLeft: "The order at %{amount} stays open.",
  stampShort: "You are short of %{amount} PiCoins for the stamp.",
  status: "You receive %{amount} PiCoins",
  step: "Step %{step} of 2",
}
const wallet = { open: true, available: 10_000 }
const forms: Forms = { locale: "en", strings }

const rare: Edition = {
  ref: "alpha:1",
  title: "Alpha",
  rarity: "rare",
  rarityName: "rare",
  season: 1,
  free: 1,
  minimum: 1_000,
  stamp: 500,
  start: null,
}
const common: Edition = { ...rare, ref: "beta:1", rarity: "common", rarityName: "common", minimum: 100, stamp: 50 }

function stateWith(values: { start?: string }, chosen: string | null = "alpha:1"): ListingState {
  return start([rare, common], { start: "", duration: "24", ...values }, chosen, "wide")
}

describe("grid view", () => {
  it("marks the chosen edition and makes it the one tab stop", () => {
    const view = gridViewOf(stateWith({}, "beta:1"))

    expect(view.cells).toEqual([
      { ref: "alpha:1", chosen: false, tabbable: false },
      { ref: "beta:1", chosen: true, tabbable: true },
    ])
  })

  it("makes the first edition the tab stop while none is chosen", () => {
    const view = gridViewOf(stateWith({}, null))

    expect(view.cells.map((cell) => cell.tabbable)).toEqual([true, false])
  })

  it("draws the loaded cells only, and the first one is the tab stop while the chosen one is not loaded", () => {
    const state = start([rare, common], { start: "", duration: "24" }, "alpha:1", "wide", ["beta:1"])

    expect(gridViewOf(state).cells).toEqual([{ ref: "beta:1", chosen: false, tabbable: true }])
  })
})

describe("fields view", () => {
  it("locks the fields and writes no hint before an edition is chosen", () => {
    expect(fieldsViewOf(stateWith({}, null), forms)).toMatchObject({ chosen: "", hint: "", locked: true })
  })

  it("writes the minimum of the chosen edition", () => {
    expect(fieldsViewOf(stateWith({}), forms)).toMatchObject({
      chosen: "alpha:1",
      hint: "At least 1,000 for a rare",
      locked: false,
      duration: "24",
    })
  })

  it("shows a refusal under its field once validated, and none before", () => {
    const state = stateWith({ start: "abc" })

    expect(fieldsViewOf(state, forms).start.error).toBeNull()
    expect(fieldsViewOf(validate(state), forms).start.error).toBe(strings.invalidPrice)
  })

  it("names the minimum and the rarity in the refusal of a low start", () => {
    const state = validate(stateWith({ start: "10" }))

    expect(state.shown && refusalText(state.shown, state, forms)).toBe("At least 1,000 for a rare.")
  })

  it("asks for a whole number when the start is not a price", () => {
    expect(fieldsViewOf(validate(stateWith({ start: "x" })), forms).start.error).toBe(strings.invalidPrice)
  })

  it("clears the refusal on the next edit", () => {
    const shown = validate(stateWith({ start: "10" }))

    expect(fieldsViewOf(setStart(shown, "1000"), forms).start.error).toBeNull()
  })
})

describe("summary view", () => {
  it("shows the stamp and no other figure while the start is empty", () => {
    expect(summaryViewOf(stateWith({}), forms, wallet)).toEqual({
      stamp: 500,
      commission: null,
      received: null,
      disabled: false,
      shortfall: null,
      status: "",
    })
  })

  it("shows the lines and the status sentence for a start", () => {
    const state = figured(stateWith({ start: "1300" }), { commission: 130, received: 1_170, opening: null, left: [] })

    expect(summaryViewOf(state, forms, wallet)).toEqual({
      stamp: 500,
      commission: 130,
      received: 1_170,
      disabled: false,
      shortfall: null,
      status: "You receive 1,170 PiCoins",
    })
  })

  it("shows no figure and no status while the server has not answered", () => {
    const view = summaryViewOf(stateWith({ start: "9007199254740993" }), forms, wallet)

    expect(view).toMatchObject({ stamp: 500, commission: null, received: null, status: "" })
  })

  it("says how much the stamp is short of and disables the button when the balance cannot pay it", () => {
    expect(summaryViewOf(stateWith({ start: "1300" }), forms, { open: true, available: 120 })).toMatchObject({
      disabled: true,
      shortfall: "You are short of 380 PiCoins for the stamp.",
    })
    expect(summaryViewOf(stateWith({}), forms, { open: true, available: 500 })).toMatchObject({
      disabled: false,
      shortfall: null,
    })
  })

  it("disables the button before an edition is chosen and while the market is closed", () => {
    expect(summaryViewOf(stateWith({}, null), forms, wallet)).toMatchObject({ stamp: null, disabled: true })
    expect(summaryViewOf(stateWith({}), forms, { ...wallet, open: false }).disabled).toBe(true)
  })

  it("writes the status in the player's locale", () => {
    expect(statusOf(1_170, { locale: "fr", strings })).toBe("You receive 1\u00A0170 PiCoins")
    expect(statusOf(null, forms)).toBe("")
  })
})

describe("the slot offer's link", () => {
  const offer = "https://gameble.test/en/slots/sales/11"

  it("carries the chosen copy beside the parameters it already has", () => {
    expect(slotOfferHref(offer, "alpha:1")).toBe(`${offer}?ref=alpha%3A1`)
    expect(slotOfferHref(`${offer}?page=2`, "alpha:1")).toBe(`${offer}?page=2&ref=alpha%3A1`)
  })

  it("replaces the copy chosen before", () => {
    expect(slotOfferHref(`${offer}?ref=alpha%3A1&page=2`, "beta:1")).toBe(`${offer}?ref=beta%3A1&page=2`)
  })

  it("drops the copy once none is chosen and keeps the other parameters", () => {
    expect(slotOfferHref(`${offer}?ref=alpha%3A1&page=2`, null)).toBe(`${offer}?page=2`)
    expect(slotOfferHref(offer, null)).toBe(offer)
  })
})

describe("step text", () => {
  it("names the step", () => {
    expect(stepText(stateWith({}, null), forms)).toBe("Step 1 of 2")
    expect(stepText(stateWith({}), forms)).toBe("Step 2 of 2")
  })
})

import { describe, expect, it } from "vitest"
import {
  choose,
  figured,
  know,
  layoutAsked,
  lines,
  opening,
  refusal,
  setDuration,
  setStart,
  sheetShown,
  start,
  validate,
  type Edition,
  type Figures,
  type ListingState,
} from "./listing_form"

const rare: Edition = {
  ref: "alpha:1",
  title: "Alpha",
  rarity: "rare",
  rarityName: "rare",
  season: 1,
  free: 2,
  minimum: 1_000,
  stamp: 500,
  start: null,
}
const common: Edition = { ...rare, ref: "beta:1", title: "Beta", rarity: "common", minimum: 100, stamp: 50 }

const typed = { start: "", duration: "24" }

function chosenState(values: Partial<typeof typed> = {}): ListingState {
  return start([rare, common], { ...typed, ...values }, "alpha:1", "wide")
}

describe("choosing", () => {
  it("ignores a ref that is not an edition of the grid", () => {
    expect(start([rare], typed, "gone:1", "wide").chosen).toBeNull()
    const state = start([rare], typed, null, "wide")
    expect(choose(state, "gone:1")).toBe(state)
  })

  it("opens the sheet on a phone, again for the same edition once closed, and never on a wide screen", () => {
    const chosen = choose(start([rare, common], typed, null, "phone"), "beta:1")
    const closed = sheetShown(chosen, false)

    expect(chosen).toMatchObject({ chosen: "beta:1", sheetOpen: true })
    expect(closed).toMatchObject({ chosen: "beta:1", sheetOpen: false })
    expect(choose(closed, "beta:1").sheetOpen).toBe(true)
    expect(layoutAsked(chosen, "wide").sheetOpen).toBe(false)
    expect(choose(start([rare, common], typed, null, "wide"), "beta:1").sheetOpen).toBe(false)
  })

  it("opens no sheet while no edition is chosen", () => {
    expect(sheetShown(start([rare, common], typed, null, "phone"), true).sheetOpen).toBe(false)
  })

  it("keeps what was typed when another edition is chosen", () => {
    const state = choose(chosenState({ start: "1500" }), "beta:1")

    expect(state.start).toBe("1500")
  })
})

describe("the start the server prefilled", () => {
  const ordered: Edition = { ...rare, minimum: 100, start: 280 }
  const withOrders = (values: Partial<typeof typed> = {}): ListingState =>
    start([ordered, common], { ...typed, ...values }, null, "wide")

  it("fills the start when the seller has not typed", () => {
    expect(choose(withOrders(), "alpha:1", "en").start).toBe("280")
    expect(choose(withOrders(), "alpha:1", "fr").start).toBe("280")
    expect(choose(start([{ ...ordered, start: 1_200 }], typed, null, "wide"), "alpha:1", "en").start).toBe("1,200")
  })

  it("keeps what the seller typed", () => {
    expect(choose(withOrders({ start: "1500" }), "alpha:1").start).toBe("1500")
  })

  it("replaces a prefill that the next edition does not share", () => {
    const prefilled = choose(withOrders(), "alpha:1")

    expect(choose(prefilled, "beta:1").start).toBe("")
  })

  it("drops the figures of another edition and keeps those of the same one", () => {
    const figures: Figures = { commission: 1, received: 2, opening: null, left: [] }
    const shown = figured(chosenState({ start: "1300" }), figures)

    expect(choose(shown, "alpha:1").figures).toBe(figures)
    expect(choose(shown, "beta:1").figures).toBeNull()
  })
})

describe("the figures the server sent", () => {
  const figures: Figures = { commission: 130, received: 1_170, opening: 368, left: [280] }

  it("shows the opening price and the orders left under the start", () => {
    expect(opening(figured(chosenState({ start: "300" }), figures))).toEqual({ price: 368, left: [280] })
  })

  it("says nothing without orders, without figures or without a valid start", () => {
    const none: Figures = { commission: 130, received: 1_170, opening: null, left: [] }

    expect(opening(figured(chosenState({ start: "300" }), none))).toBeNull()
    expect(opening(chosenState({ start: "300" }))).toBeNull()
    expect(opening(figured(chosenState({ start: "abc" }), figures))).toBeNull()
  })

  it("names no price when every order is under the start", () => {
    const under: Figures = { commission: 130, received: 1_170, opening: null, left: [400, 350] }

    expect(opening(figured(chosenState({ start: "500" }), under))).toEqual({ price: null, left: [400, 350] })
  })
})

describe("transitions", () => {
  it("each edit clears the refusal shown", () => {
    const shown = validate(chosenState({ start: "10" }))
    expect(shown.shown).not.toBeNull()

    expect(setStart(shown, "1000").shown).toBeNull()
  })

  it("keeps the same state for a duration that does not change", () => {
    const state = chosenState()

    expect(setDuration(state, "24")).toBe(state)
    expect(setDuration(state, "72").duration).toBe("72")
  })

  it("keeps the same state for a layout that does not change", () => {
    const state = chosenState()

    expect(layoutAsked(state, "wide")).toBe(state)
    expect(layoutAsked(state, "phone").layout).toBe("phone")
  })
})

describe("refusal", () => {
  it("has none before an edition is chosen", () => {
    expect(refusal(start([rare], typed, null, "wide"))).toBeNull()
  })

  it.each(["", "0", "12x", "1.5", "12,5", "1,00", "-4"])("refuses the start %j as not a price", (value) => {
    expect(refusal(chosenState({ start: value }))).toEqual({ field: "start", code: "invalidPrice" })
  })

  it("refuses a start under the minimum, and accepts the minimum itself", () => {
    expect(refusal(chosenState({ start: "999" }))).toEqual({ field: "start", code: "belowMinimum" })
    expect(refusal(chosenState({ start: "1000" }))).toBeNull()
  })

  it.each(["1,000", "1 000", "1 000", "1 000"])("reads the grouped start %j as a price", (value) => {
    expect(refusal(chosenState({ start: value }))).toBeNull()
  })

  it("shows the refusal only once validated", () => {
    const state = chosenState({ start: "5" })

    expect(state.shown).toBeNull()
    expect(validate(state).shown).toEqual({ field: "start", code: "belowMinimum" })
  })
})

describe("lines", () => {
  const figures: Figures = { commission: 130, received: 1_170, opening: null, left: [] }

  it("has none before an edition is chosen", () => {
    expect(lines(start([rare], typed, null, "wide"))).toBeNull()
  })

  it("gives the stamp and the commission and amount received the server sent", () => {
    expect(lines(figured(chosenState({ start: "1300" }), figures))).toEqual({
      stamp: 500,
      commission: 130,
      received: 1_170,
    })
  })

  it("gives the stamp alone while the figures are not there yet", () => {
    expect(lines(chosenState({ start: "1300" }))).toEqual({ stamp: 500, commission: null, received: null })
  })

  it("gives the stamp alone while the start is empty or not digits", () => {
    expect(lines(figured(chosenState(), figures))).toEqual({ stamp: 500, commission: null, received: null })
    expect(lines(figured(chosenState({ start: "12x" }), figures))).toEqual({
      stamp: 500,
      commission: null,
      received: null,
    })
  })
})

describe("the loaded cells", () => {
  it("keeps the chosen edition and its amounts when a filter reload takes its cell away", () => {
    const reloaded = know(chosenState({ start: "1500" }), [], ["beta:1"])
    expect(reloaded).toMatchObject({ chosen: "alpha:1", loaded: ["beta:1"] })
    expect(lines(reloaded)?.stamp).toBe(500)
  })

  it("lets a cell of a page appended later be chosen", () => {
    const later: Edition = { ...common, ref: "gamma:1" }
    const state = start([rare], typed, null, "wide")
    expect(choose(state, "gamma:1")).toBe(state)
    expect(choose(know(state, [later], ["alpha:1", "gamma:1"]), "gamma:1").chosen).toBe("gamma:1")
  })
})

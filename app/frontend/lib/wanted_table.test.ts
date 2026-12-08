import { describe, expect, it } from "vitest"
import {
  choose,
  pending,
  prefill,
  setDuration,
  setStart,
  start,
  totals,
  type Picked,
  type WantedLine,
  type WantedTableState,
} from "./wanted_table"

const line = (ref: string, over: Partial<WantedLine> = {}): WantedLine => ({
  ref,
  title: ref.toUpperCase(),
  copies: 1,
  value: 50,
  minimum: 78,
  stamp: 20,
  average: null,
  orders: [],
  ...over,
})

const blank: Picked = { choice: null, start: "", duration: "24" }

type Draw = { capLeft?: number; picked?: Record<string, Picked>; available?: number; saleRoom?: number }

const draw = (
  lines: WantedLine[],
  { capLeft = 12_000, picked = {}, available = 1_000_000, saleRoom = 100 }: Draw = {},
): WantedTableState =>
  start(lines, Object.fromEntries(lines.map((each) => [each.ref, picked[each.ref] ?? blank])), {
    capLeft,
    basisPoints: 1_000,
    available,
    saleRoom,
  })

const choices = (state: WantedTableState): (string | null | undefined)[] =>
  state.lines.map((each) => state.picked[each.ref]?.choice)

describe("the Prefill rule", () => {
  it("opens its auction at the lowest backing order's price so every order converts", () => {
    const state = prefill(draw([line("a", { orders: [400, 350], average: 1_000 })]))
    expect(state.picked.a).toEqual({ choice: "auction", start: "350", duration: "24" })
  })

  it("opens at the average with no order, else at the minimum", () => {
    expect(prefill(draw([line("a", { average: 1_000 })])).picked.a?.start).toBe("1000")
    expect(prefill(draw([line("a")])).picked.a?.start).toBe("78")
  })

  it("never opens under the minimum", () => {
    expect(prefill(draw([line("a", { orders: [300] })])).picked.a?.start).toBe("300")
    expect(prefill(draw([line("a", { orders: [40] })])).picked.a?.start).toBe("78")
  })

  it("entrusts when its stamps cannot be paid and the copies fit under the cap", () => {
    expect(prefill(draw([line("a", { stamp: 20 })], { available: 19 })).picked.a?.choice).toBe("entrust")
    expect(prefill(draw([line("a", { stamp: 20 })], { capLeft: 10, available: 19 })).picked.a?.choice).toBe("auction")
  })

  it("counts the stamps of an auction before it and the copies entrusted before it when it checks its stamps", () => {
    const stamps = [line("a", { stamp: 20 }), line("b", { stamp: 20 })]
    expect(prefill(draw(stamps, { available: 30 })).picked.b?.choice).toBe("entrust")
    const entrusted = [line("a", { value: 50 }), line("b", { stamp: 20 })]
    const picked = { a: { choice: "entrust", start: "", duration: "24" } satisfies Picked }
    expect(prefill(draw(entrusted, { picked, available: 0 })).picked.b?.choice).toBe("auction")
  })

  it("entrusts a line that does not fit the sale room left and auctions the next that fits", () => {
    const lines = [line("a", { copies: 2 }), line("b", { average: 200 }), line("c")]
    const state = prefill(draw(lines, { saleRoom: 1 }))
    expect(choices(state)).toEqual(["entrust", "auction", "entrust"])
    expect(state.picked.b?.start).toBe("200")
  })

  it("counts the copies an auction posted before it takes from the sale room", () => {
    const picked = { a: { choice: "auction", start: "100", duration: "24" } satisfies Picked }
    const lines = [line("a", { copies: 2 }), line("b")]
    expect(prefill(draw(lines, { picked, saleRoom: 2 })).picked.b?.choice).toBe("entrust")
    expect(prefill(draw(lines, { picked, saleRoom: 3 })).picked.b?.choice).toBe("auction")
  })

  it("entrusts a line without room only while it fits the cap left, walked in table order", () => {
    const lines = [line("a", { copies: 2 }), line("b", { average: 200 }), line("c", { value: 40 })]
    const state = prefill(draw(lines, { capLeft: 140, saleRoom: 0 }))
    expect(choices(state)).toEqual(["entrust", "auction", "entrust"])
    expect(state.picked.b?.start).toBe("200")
  })

  it("starts an auction at the minimum for a line over the cap with no average", () => {
    expect(prefill(draw([line("a")], { capLeft: 10, saleRoom: 0 })).picked.a).toEqual({
      choice: "auction",
      start: "78",
      duration: "24",
    })
  })

  it("keeps a posted choice and a typed price", () => {
    const picked: Record<string, Picked> = {
      a: { choice: "entrust", start: "", duration: "24" },
      b: { choice: "auction", start: "120", duration: "72" },
      c: { choice: null, start: "120", duration: "72" },
    }
    const state = prefill(draw([line("a", { orders: [900] }), line("b", { average: 500 }), line("c")], { picked }))
    expect(state.picked.a?.choice).toBe("entrust")
    expect(state.picked.b).toEqual({ choice: "auction", start: "120", duration: "72" })
    expect(state.picked.c).toEqual({ choice: "auction", start: "120", duration: "72" })
  })
})

describe("the dock's totals", () => {
  it("adds the copies entrusted under the cap and the auctions net of the commission", () => {
    const lines = [line("a", { copies: 3 }), line("b", { copies: 2, stamp: 10 }), line("c", { copies: 2, value: 100 })]
    const state = prefill(draw(lines, { capLeft: 250 }))
    const chosen = setStart(choose(choose(choose(state, "a", "entrust"), "b", "auction"), "c", "entrust"), "b", "1 000")
    const sum = totals(chosen)
    expect(sum).toMatchObject({ now: 250, entrusted: 4 })
    expect(sum).toMatchObject({ listed: 2, listedGross: 2_000, listedAmount: 1_800, stamps: 20 })
    expect(sum).toMatchObject({ over: 1, overTitles: ["C"], overSlots: 0 })
  })

  it("counts no proceeds for an auction without a valid start", () => {
    const state = choose(prefill(draw([line("a")])), "a", "auction")
    expect(totals(setStart(state, "a", "abc"))).toMatchObject({ listed: 1, listedAmount: 0, stamps: 20 })
  })

  it("prices entrusting everything at what fits under the cap", () => {
    const state = prefill(draw([line("a", { copies: 2, value: 100 }), line("b", { value: 50 })], { capLeft: 160 }))
    expect(totals(state).allEntrust).toBe(150)
  })

  it("counts the copies put up for auction beyond the sale room", () => {
    const state = prefill(draw([line("a", { copies: 2 }), line("b")], { saleRoom: 2 }))
    expect(totals(state).overSlots).toBe(0)
    expect(totals(choose(state, "b", "auction")).overSlots).toBe(1)
    expect(totals(choose(choose(state, "b", "auction"), "a", "entrust")).overSlots).toBe(0)
  })
})

describe("the choices", () => {
  it("is pending once a choice, a price or a duration moves from the draw", () => {
    const state = prefill(draw([line("a", { orders: [900], average: 900 })]))
    expect(pending(state)).toBe(false)
    expect(pending(choose(state, "a", "entrust"))).toBe(true)
    expect(pending(setStart(state, "a", "5"))).toBe(true)
    expect(pending(setDuration(state, "a", "72"))).toBe(true)
    expect(pending(choose(choose(state, "a", "entrust"), "a", "auction"))).toBe(false)
  })
})

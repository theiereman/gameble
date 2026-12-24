// @vitest-environment happy-dom
import { Application } from "@hotwired/stimulus"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { serverTemplate } from "../lib/server_html"
import type { Totals } from "../lib/wanted_table"
import WantedDockController, { STATUS_DELAY } from "./wanted_dock_controller"
import type { WantedStrings } from "./wanted_table_controller"

const amount = (target: string): string =>
  `<span class="picoin-amount" role="img" data-wanted-dock-target="${target}"><span class="picoin-amount__figure">0</span></span>`

const MARKUP = (refusal: string): string => `
  <aside id="dock" data-controller="wanted-dock" data-wanted-dock-locale-value="en" data-wanted-dock-accessible-value="%{amount} PiCoins">
    ${amount("now")}
    <span id="entrusted" data-wanted-dock-target="entrustedCount"></span>
    <span id="listedPart" data-wanted-dock-target="listedPart" hidden><span id="listed" data-wanted-dock-target="listedCount"></span>${amount("listedGross")}${amount("listedCommission")}${amount("listedAmount")}</span>
    <span id="stampPart" data-wanted-dock-target="stampPart" hidden>${amount("stamps")}</span>
    <p id="over" data-wanted-dock-target="over" hidden></p>
    <p id="slots" data-wanted-dock-target="slots" hidden></p>
    <p id="refusal" data-wanted-dock-target="refusal" ${refusal ? "" : "hidden"}>${refusal}</p>
    <span class="wanted-dock__all" data-wanted-dock-target="all"><button type="submit" name="all" value="1"><span class="key-label"><span class="key-label__words">ENTRUST ALL ANYWAY</span></span></button></span>
    <p id="status" role="status" aria-live="polite" data-wanted-dock-target="status"></p>
  </aside>`

const STRINGS: WantedStrings = {
  amount: "%{amount} PiCoins",
  entrusted: { one: "1 card entrusted", other: "%{count} cards entrusted" },
  listed: { one: "1 card at the starting price", other: "%{count} cards at the starting price" },
  allEntrust: "ENTRUST ALL ANYWAY · %{amount}",
  status: "You receive %{amount} now.",
  overCap: {
    one: "%{count} copy will exceed your daily cap: %{cards}.",
    other: "%{count} copies will exceed your daily cap: %{cards}.",
  },
  overSlots: {
    one: "1 auction too many for your sale slots.",
    other: "%{count} auctions too many for your sale slots.",
  },
}

const REFUSAL = "Some choices need fixing. Nothing was listed or entrusted."

const sums = (over: Partial<Totals> = {}): Totals => ({
  now: 1_580,
  entrusted: 1,
  listed: 0,
  listedGross: 0,
  listedCommission: 0,
  listedAmount: 0,
  stamps: 0,
  allEntrust: 2_000,
  over: 0,
  overTitles: [],
  overSlots: 0,
  ...over,
})

let application: Application

const mount = async (refusal = ""): Promise<WantedDockController> => {
  document.body.replaceChildren(serverTemplate(MARKUP(refusal)).content)
  application = new Application()
  await application.start()
  application.register("wanted-dock", WantedDockController)
  return application.getControllerForElementAndIdentifier(
    document.getElementById("dock")!,
    "wanted-dock",
  ) as WantedDockController
}

const text = (id: string): string => document.getElementById(id)!.textContent ?? ""

beforeEach(() => {
  vi.useFakeTimers()
})

afterEach(() => {
  vi.useRealTimers()
  application.stop()
})

describe("the wanted table's dock", () => {
  it("draws each total, leaves out a part at zero and prices entrusting everything", async () => {
    const dock = await mount()
    dock.render(sums({ over: 1, overTitles: ["Pyre"] }), STRINGS)
    expect(document.querySelector("[data-wanted-dock-target=now]")!.getAttribute("aria-label")).toBe("1,580 PiCoins")
    expect(text("entrusted")).toBe("1 card entrusted")
    expect(text("listed")).toBe("0 cards at the starting price")
    expect(text("over")).toBe("1 copy will exceed your daily cap: Pyre.")
    expect(document.querySelector("button")!.textContent).toBe("ENTRUST ALL ANYWAY · 2,000")
    expect(document.getElementById("listedPart")!.hidden).toBe(true)
    expect(document.getElementById("stampPart")!.hidden).toBe(true)
    dock.render(
      sums({ entrusted: 3, listed: 2, listedGross: 200, listedCommission: 20, listedAmount: 180, stamps: 2 }),
      STRINGS,
    )
    expect(text("entrusted")).toBe("3 cards entrusted")
    expect(text("listed")).toBe("2 cards at the starting price")
    expect(document.getElementById("listedPart")!.hidden).toBe(false)
    expect(document.querySelector("[data-wanted-dock-target=listedCommission]")!.getAttribute("aria-label")).toBe(
      "20 PiCoins",
    )
    expect(document.getElementById("stampPart")!.hidden).toBe(false)
    expect(document.getElementById("over")!.hidden).toBe(true)
  })

  it("says how many auctions exceed the sale slots, and nothing once they all fit", async () => {
    const dock = await mount()
    dock.render(sums(), STRINGS)
    expect(document.getElementById("slots")!.hidden).toBe(true)
    dock.render(sums({ listed: 3, overSlots: 2 }), STRINGS)
    expect(document.getElementById("slots")!.hidden).toBe(false)
    expect(text("slots")).toBe("2 auctions too many for your sale slots.")
    dock.render(sums({ listed: 1, overSlots: 0 }), STRINGS)
    expect(document.getElementById("slots")!.hidden).toBe(true)
  })

  it("posts one polite status 500 ms after the choices rest, never at load", async () => {
    const dock = await mount()
    dock.render(sums(), STRINGS)
    vi.advanceTimersByTime(STATUS_DELAY * 2)
    expect(text("status")).toBe("")
    dock.render(sums({ now: 50 }), STRINGS)
    dock.render(sums({ now: 60 }), STRINGS)
    vi.advanceTimersByTime(STATUS_DELAY - 1)
    expect(text("status")).toBe("")
    vi.advanceTimersByTime(1)
    expect(text("status")).toBe("You receive 60 PiCoins now.")
  })

  it("reads out a refused validation's line once the table settles", async () => {
    await mount(REFUSAL)
    vi.advanceTimersByTime(STATUS_DELAY)
    expect(text("status")).toBe(REFUSAL)
  })

  it("still reads out the refusal when a choice changes within the delay", async () => {
    const dock = await mount(REFUSAL)
    dock.render(sums(), STRINGS)
    dock.render(sums({ now: 60 }), STRINGS)
    vi.advanceTimersByTime(STATUS_DELAY - 1)
    dock.render(sums({ now: 70 }), STRINGS)
    vi.advanceTimersByTime(1)
    expect(text("status")).toBe(REFUSAL)
    vi.advanceTimersByTime(STATUS_DELAY)
    expect(text("status")).toBe("You receive 70 PiCoins now.")
  })
})

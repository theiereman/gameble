// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from "vitest"
import { card, cleanBoosterScreen, openBooster, reveal } from "../test/booster_screen"

const COMMON = 1
const EPIC = 4

const label = (position: number, action: string) =>
  document.querySelector(`${card(position)} .booster-card__${action}`)?.getAttribute("aria-label")

const move = (position: number) =>
  document.querySelector<HTMLElement>(`${card(position)} .booster-card__move:not([hidden])`)

describe("the booster stage's card actions on the server markup", () => {
  afterEach(cleanBoosterScreen)

  it("reposts a revealed card from under it with a toast, the hand staying as it is", async () => {
    const { calls } = await openBooster({ "POST /en/cards/portal/seasons/1/repost": { status: 204 } })
    const toasts: CustomEvent[] = []
    window.addEventListener("gameble:toast", (event) => toasts.push(event as CustomEvent))
    document.querySelector<HTMLElement>(`${card(EPIC)} .booster-card__repost`)?.click()
    await vi.advanceTimersByTimeAsync(10)
    expect(calls.filter((call) => call.url.endsWith("/repost"))).toEqual([])

    await reveal(EPIC)

    expect(label(EPIC, "repost")).toBe("Repost Portal")

    document.querySelector<HTMLElement>(`${card(EPIC)} .booster-card__repost`)?.click()
    await vi.advanceTimersByTimeAsync(10)

    expect(calls.filter((call) => call.url.endsWith("/repost")).map((call) => call.method)).toEqual(["POST"])
    expect(toasts.map((toast) => toast.detail)).toEqual([{ message: "Card reposted to the feed.", tone: "notice" }])
    expect(document.querySelectorAll(".booster-card[data-revealed]")).toHaveLength(1)
    expect(document.querySelector(`${card(EPIC)} .booster-card__repost`)).not.toBeNull()
  })

  it("with the market open, entrusts or sells a revealed card at once from under it, with an undo while it waits", async () => {
    const { calls } = await openBooster({ "POST /en/market/entrust": { status: 204 } })
    await reveal(EPIC)
    expect(label(EPIC, "entrust")).toBe("Entrust Portal to the Brotherhood")
    expect(label(EPIC, "sell")).toBe("Sell Portal on the market")

    document.querySelector<HTMLElement>(`${card(EPIC)} .booster-card__sell`)?.click()
    await vi.advanceTimersByTimeAsync(10)
    expect(move(EPIC)?.textContent).toContain("On sale from 223 PiCoins")
    move(EPIC)?.querySelector("button")?.click()
    await vi.advanceTimersByTimeAsync(10)
    expect(move(EPIC)).toBeNull()
    expect(document.querySelector(`${card(EPIC)} .booster-card__sell`)).not.toBeNull()

    document.querySelector<HTMLElement>(`${card(EPIC)} .booster-card__entrust`)?.click()
    await vi.advanceTimersByTimeAsync(10)
    expect(move(EPIC)?.textContent).toContain("Entrusted for 150 PiCoins")
    expect(move(EPIC)?.querySelector("button")?.textContent).toMatch(/undo/i)
    expect(calls.filter((call) => call.url.includes("/market/"))).toEqual([])

    window.dispatchEvent(new Event("pagehide"))
    await vi.advanceTimersByTimeAsync(10)
    const posted = calls.filter((call) => call.url.includes("/market/"))
    expect(posted.map((call) => new URL(call.url).pathname)).toEqual(["/en/market/entrust"])
    expect((await posted[0].formData()).get("selection")).toBe("portal:1=1")
  })

  it("with the market open, a revealed Common is entrusted from under it and never sold", async () => {
    await openBooster()

    await reveal(COMMON)

    expect(label(COMMON, "entrust")).toBe("Entrust Tin Soldier to the Brotherhood")
    expect(document.querySelector(`${card(COMMON)} .booster-card__sell`)).toBeNull()
  })
})

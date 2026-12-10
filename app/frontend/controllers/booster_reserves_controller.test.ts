// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest"
import { activateCanister, cleanBoosterScreen, mountBooster, onPhone, settle } from "../test/booster_screen"

const tab = (name: string) => document.querySelector<HTMLButtonElement>(`[role=tab][data-reserve=${name}]`)!
const text = (selector: string) => document.querySelector(selector)?.textContent?.replace(/\s+/g, " ").trim()
const root = () => document.querySelector<HTMLElement>("#booster")!
const opened = (calls: Request[]) =>
  calls.filter((call) => new URL(call.url).pathname === "/en/packs").map((call) => new URL(call.url).search)

describe("the capsule screen's reserve tabs on the server markup", () => {
  afterEach(cleanBoosterScreen)

  it("selects the standard tab with both kinds and opening the special capsule leaves the standard reserve alone", async () => {
    const { calls } = await mountBooster({ "POST /en/packs": { status: 204 } })

    expect(tab("standard").getAttribute("aria-selected")).toBe("true")
    expect(tab("standard").textContent).toMatch(/standard · 2/i)
    expect(tab("special").disabled).toBe(false)
    expect(tab("special").textContent).toMatch(/special · 1/i)

    tab("special").click()
    await settle(10)
    expect(tab("special").getAttribute("aria-selected")).toBe("true")
    expect(text(".booster__origin")).toMatch(/daily capsule/i)
    activateCanister()
    await settle()

    expect(document.querySelectorAll(".booster-card[data-dealt]")).toHaveLength(3)
    expect(new Set(opened(calls))).toEqual(new Set(["?pack=TOKEN&reserve=special"]))
    expect(tab("special").disabled).toBe(true)
    expect(tab("special").textContent).toMatch(/special · 0/i)
    expect(tab("standard").getAttribute("aria-selected")).toBe("true")
  })

  it("on a phone, choosing the special tab after a standard hand shows the special capsule ahead and opens it", async () => {
    onPhone()
    const { calls } = await mountBooster({ "POST /en/packs": { status: 204 } })
    expect(root().dataset.layout).toBe("phone")
    expect(text(".booster__canister-facts")).toBe("5 cards")
    tab("special").click()
    await settle(10)
    expect(text(".booster__canister-facts")).toBe("3 cards")
    tab("standard").click()
    await settle(10)
    expect(text(".booster__canister-facts")).toBe("5 cards")

    activateCanister()
    await settle()
    expect(document.querySelectorAll(".booster-tray__slot")).toHaveLength(5)
    document.querySelector<HTMLButtonElement>("[data-booster-actions-target=revealAll]")?.click()
    await settle(60000)
    expect(root().dataset.status).toBe("complete")
    expect(root().dataset.origin).toBeUndefined()
    expect(document.querySelector(".booster-canister")?.getAttribute("aria-label")).toContain("5 cards")

    tab("special").click()
    await settle(10)
    expect(tab("special").getAttribute("aria-selected")).toBe("true")
    expect(root().dataset.reserve).toBe("special")
    expect(root().dataset.origin).toBe("bonus")
    expect(document.querySelector(".booster-canister")?.getAttribute("aria-label")).toContain("3 cards")
    document.querySelector<HTMLButtonElement>("button.booster__open")?.click()
    await settle()

    expect(root().dataset.status).toBe("inventory")
    expect(document.querySelectorAll(".booster-card[data-dealt]")).toHaveLength(3)
    expect(tab("special").disabled).toBe(true)
    expect(tab("special").textContent).toMatch(/special · 0/i)
    expect(tab("standard").textContent).toMatch(/standard · 1/i)
    expect(opened(calls)).toContain("?pack=TOKEN&reserve=standard")
  })
})

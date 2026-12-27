// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from "vitest"
import pageHtml from "../../../test/frontend_fixtures/booster_page.html?raw"
import { fakeTurbo } from "../test/fake_turbo"
import { mount, stopMounted } from "../test/mount"

describe("the booster screen mounted on its server markup", () => {
  afterEach(() => {
    stopMounted()
    vi.unstubAllGlobals()
  })

  it("starts from the bank its template carries and has no data in an Object value", async () => {
    await mount(pageHtml, "all")
    const root = document.querySelector<HTMLElement>("#booster")!

    expect(root.querySelector(".booster__info")?.textContent?.replace(/\s+/g, " ")).toContain("2 capsules in reserve")
    expect(root.dataset.boosterBankValue).toBeUndefined()
    expect(root.dataset.boosterMarketValue).toBeUndefined()
    expect(root.dataset.boosterHeldValue).toBeUndefined()
  })

  it.each([
    ["daily_mission", "MISSION CAPSULE"],
    ["weekly_mission", "MISSION CAPSULE"],
    ["referral", "REFERRAL CAPSULE"],
  ])("names a %s capsule on the panel and on the capsule once the special reserve is chosen", async (kind, origin) => {
    await mount(pageHtml.replace('data-next-special-kind="bonus"', `data-next-special-kind="${kind}"`), "all")

    document.querySelector<HTMLButtonElement>(".booster-reserves__tab[data-reserve=special]")?.click()

    const names = document.querySelectorAll<HTMLElement>(
      "[data-booster-info-target=origin], [data-booster-canister-target=origin]",
    )
    expect([...names].map((name) => name.textContent)).toEqual([origin, origin])
    expect([...names].filter((name) => name.closest("[hidden]"))).toEqual([])
  })

  it("opens the held capsule of the reserve by its token", async () => {
    const send = vi.fn().mockReturnValue(new Promise<Response>(() => {}))
    vi.stubGlobal("fetch", send)
    fakeTurbo()
    const requested = (): string[] => send.mock.calls.map(([url]) => String(url))
    await mount(pageHtml, "all")

    document.querySelector<HTMLButtonElement>("[data-booster-actions-target=open]")?.click()

    await vi.waitFor(() =>
      expect(requested().filter((url) => url.includes("packs"))).toEqual(["/en/packs?pack=TOKEN&reserve=standard"]),
    )
  })
})

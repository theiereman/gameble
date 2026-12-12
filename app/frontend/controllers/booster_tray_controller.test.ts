// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest"
import { activateCanister, cleanBoosterScreen, mountBooster, onPhone, settle } from "../test/booster_screen"

const slots = () => [...document.querySelectorAll<HTMLElement>(".booster-tray__slot--filled")]
const zoom = () => document.querySelector<HTMLDialogElement>("dialog.booster-zoom")!
const title = () => zoom().querySelector("h2")?.textContent
const announcements = () =>
  [...document.querySelectorAll("[data-booster-target=live] > span")].map((span) => span.textContent)

async function storedHand() {
  onPhone()
  const mounted = await mountBooster({ "POST /en/packs": { status: 204 } })
  activateCanister()
  await settle()
  document.querySelector<HTMLButtonElement>("[data-booster-actions-target=revealAll]")?.click()
  await settle(60000)
  return mounted
}

describe("the booster tray on a phone, on the server markup", () => {
  afterEach(cleanBoosterScreen)

  it("Reveal all stores every card in the tray with one summary and the focus on the next booster", async () => {
    await storedHand()

    expect(slots()).toHaveLength(5)
    expect(announcements().filter((line) => line?.includes("cards revealed"))).toEqual([
      "5 cards revealed: Epic × 3, Common × 2.",
    ])
    expect(document.querySelectorAll(".booster__pile .booster-card")).toHaveLength(0)
    expect(document.querySelector("#booster")?.getAttribute("data-status")).toBe("complete")
    expect(document.activeElement).toBe(document.querySelector(".booster__open"))
  })

  it("opens the card zoom from a filled slot, steps through the tray, and gives the focus back to the slot on Escape", async () => {
    const { turbo } = await storedHand()
    expect(slots()[1].getAttribute("aria-label")).toMatch(/^Portal .*Epic\. Enlarge\.$/)

    slots()[0].click()
    await settle(10)
    expect(zoom().open).toBe(true)
    expect(zoom().getAttribute("aria-labelledby")).toBe("booster-zoom-title")
    expect(title()).toBe("Tin Soldier")
    expect(zoom().querySelector(".booster-zoom__nav--previous")).toHaveProperty("disabled", true)
    for (const next of ["Portal", "Tin Soldier", "Portal", "Portal"]) {
      zoom().querySelector<HTMLElement>(".booster-zoom__nav--next")!.click()
      await settle(10)
      expect(title()).toBe(next)
    }
    expect(zoom().querySelector(".booster-zoom__nav--next")).toHaveProperty("disabled", true)

    zoom().close()
    await settle(10)
    expect(zoom().open).toBe(false)
    expect(document.activeElement).toBe(document.querySelector(".booster-tray__item:nth-child(5) .booster-tray__slot"))

    slots()[1].click()
    await settle(10)
    zoom().querySelector<HTMLElement>(".booster-zoom__see")!.click()
    await settle(10)
    expect(turbo.visit).toHaveBeenCalledWith("/en/cards/portal?pack=TOKEN&slot=2")
  })
})

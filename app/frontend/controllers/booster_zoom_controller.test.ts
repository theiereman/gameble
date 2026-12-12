// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest"
import { card, cleanBoosterScreen, openBooster, reveal, settle } from "../test/booster_screen"

const zoom = () => document.querySelector<HTMLDialogElement>("dialog.booster-zoom")!
const title = () => zoom().querySelector("h2")?.textContent
const click = (selector: string) => document.querySelector<HTMLElement>(selector)!.click()

async function enlarge(position: number) {
  click(`${card(position)} .booster-card__front .card`)
  await settle(10)
}

describe("the booster card zoom on the server markup", () => {
  afterEach(cleanBoosterScreen)

  it("opens on a revealed card with its facts and steps through the revealed cards only", async () => {
    await openBooster()
    await reveal(1)
    await reveal(2)

    await enlarge(1)

    expect(zoom().open).toBe(true)
    expect(title()).toBe("Tin Soldier")
    expect(zoom().querySelector(".booster-zoom__line")?.textContent).toMatch(/common/i)
    expect(zoom().querySelector(".booster-zoom__nav--previous")).toHaveProperty("disabled", true)
    click(".booster-zoom__nav--next")
    await settle(10)
    expect(title()).toBe("Portal")
    expect(zoom().querySelector(".booster-zoom__nav--next")).toHaveProperty("disabled", true)
    expect(zoom().querySelector(".booster-zoom__nav--previous")).toHaveProperty("disabled", false)
  })

  it("does not open on a card still face down", async () => {
    await openBooster()

    click(`${card(3)} .booster-card__hit`)
    await settle(10)

    expect(zoom().open).toBe(false)
  })

  it("closes with the focus back on the card it came from, and See the card leads to its page", async () => {
    const { turbo } = await openBooster()
    await reveal(2)
    await enlarge(2)

    zoom().close()
    await settle(10)

    expect(zoom().open).toBe(false)
    expect(document.activeElement).toBe(document.querySelector(`${card(2)} .booster-card__hit`))

    await enlarge(2)
    const see = zoom().querySelector<HTMLAnchorElement>(".booster-zoom__see")!
    expect(see.getAttribute("href")).toBe("/en/cards/portal?pack=TOKEN&slot=2")
    see.click()
    await settle(10)
    expect(turbo.visit).toHaveBeenCalledWith("/en/cards/portal?pack=TOKEN&slot=2")
  })
})

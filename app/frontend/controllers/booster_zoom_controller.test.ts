// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest"
import { card, cleanBoosterScreen, openBooster, reveal, settle } from "../test/booster_screen"

const zoom = () => document.querySelector<HTMLDialogElement>("dialog.booster-zoom")!
const title = () => zoom().querySelector("h2")?.textContent
const facts = () => zoom().querySelector<HTMLElement>("turbo-frame#card-facts")!
const packInAddress = () => new URL(location.href).searchParams.get("pack")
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
    expect(zoom().querySelector(".card-detail__number")?.textContent).toBe("S1 · #1")
    expect(facts().getAttribute("src")).toBe("/en/cards/tin-soldier?pack=TOKEN&slot=1")
    expect(facts().inert).toBe(true)
    expect(zoom().querySelector(".card-detail__nav--previous")).toHaveProperty("disabled", true)
    click(".card-detail__nav--next")
    await settle(10)
    expect(title()).toBe("Portal")
    expect(zoom().querySelector(".card-detail__nav--next")).toHaveProperty("disabled", true)
    expect(zoom().querySelector(".card-detail__nav--previous")).toHaveProperty("disabled", false)
  })

  it("does not open on a card still face down", async () => {
    await openBooster()

    click(`${card(3)} .booster-card__hit`)
    await settle(10)

    expect(zoom().open).toBe(false)
  })

  it("closes with the focus back on the card it came from, and a link of its facts keeps the hand for the way back", async () => {
    await openBooster()
    await reveal(2)
    await enlarge(2)

    zoom().close()
    await settle(10)

    expect(zoom().open).toBe(false)
    expect(document.activeElement).toBe(document.querySelector(`${card(2)} .booster-card__hit`))

    await enlarge(2)
    const link = document.createElement("a")
    link.href = "/en/library/studio/valve"
    link.addEventListener("click", (event) => event.preventDefault())
    facts().append(link)
    expect(packInAddress()).toBeNull()
    link.click()
    await settle(10)
    expect(packInAddress()).toBe("TOKEN")
  })
})

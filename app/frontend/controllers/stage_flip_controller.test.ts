// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import meHtml from "../../../test/frontend_fixtures/me_page.html?raw"
import { mount } from "../test/mount"
import MeController from "./me_controller"
import StageFlipController from "./stage_flip_controller"

const stage = () => document.querySelector<HTMLElement>(".profile-stage")!
const button = () => document.querySelector<HTMLButtonElement>("[data-stage-flip-target=button]")!
const faces = () => [...stage().querySelectorAll<HTMLElement>(".card-link")]
const backs = () => [...stage().querySelectorAll<HTMLImageElement>("[data-me-target=stageBack]")]

const mountMe = () => mount(meHtml, { me: MeController, "stage-flip": StageFlipController })

describe("the stage's flip button on the server markup", () => {
  it("turns the cards over, their faces inert, and back face up", async () => {
    await mountMe()
    expect(faces()).toHaveLength(2)

    button().click()
    expect(stage().hasAttribute("data-flipped")).toBe(true)
    expect(button().getAttribute("aria-pressed")).toBe("true")
    expect(faces().map((face) => face.inert)).toEqual([true, true])

    button().click()
    expect(stage().hasAttribute("data-flipped")).toBe(false)
    expect(button().getAttribute("aria-pressed")).toBe("false")
    expect(faces().map((face) => face.inert)).toEqual([false, false])
  })

  it("shows a back equipped meanwhile on the stage's cards", async () => {
    await mountMe()
    expect(backs()[0].getAttribute("src")).toContain("back-standard-xl")

    document
      .querySelector(".me")!
      .dispatchEvent(new CustomEvent("back-picker:equipped", { detail: { back: "set-theme-rpg", season: null } }))

    for (const image of backs()) {
      expect(image.getAttribute("src")).toContain("back-theme-rpg-xl")
      expect(image.alt === "" || image.alt === "Card back: RPG").toBe(true)
    }
    expect(backs().some((image) => image.alt === "Card back: RPG")).toBe(true)
    expect(document.querySelector<HTMLElement>(".me")!.dataset.wornBack).toBe("set-theme-rpg")
  })
})

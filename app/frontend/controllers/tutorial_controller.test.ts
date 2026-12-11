// @vitest-environment happy-dom
import { beforeEach, describe, expect, it, vi } from "vitest"
import markup from "../../../test/frontend_fixtures/duel_tutorial.html?raw"
import { mount } from "../test/mount"
import BottomSheetController from "./bottom_sheet_controller"
import TutorialController, { TUTORIAL_SEEN_KEY } from "./tutorial_controller"

const controllers = { "bottom-sheet": BottomSheetController, tutorial: TutorialController }

// Stimulus connects an outlet a tick after the controllers.
async function openScreen(html: string = markup) {
  await mount(html, controllers)
  await new Promise((resolve) => setTimeout(resolve))
}

const dialog = () => document.querySelector<HTMLDialogElement>("#duel-tutorial")!
const videos = () => Array.from(document.querySelectorAll("video"))
const next = () => document.querySelector<HTMLButtonElement>("[data-tutorial-target=next]")!
const back = () => document.querySelector<HTMLButtonElement>("[data-tutorial-target=back]")!
const shownStep = () =>
  Array.from(document.querySelectorAll<HTMLElement>("[data-tutorial-target=step]")).findIndex((step) => !step.hidden)

describe("duel tutorial", () => {
  let play: ReturnType<typeof vi.spyOn>

  beforeEach(() => {
    delete document.documentElement.dataset.motion
    play = vi.spyOn(HTMLMediaElement.prototype, "play").mockResolvedValue(undefined)
    vi.spyOn(HTMLMediaElement.prototype, "pause").mockReturnValue(undefined)
  })

  it("opens by itself once, fetching and playing the first video alone", async () => {
    await openScreen()

    expect(dialog().open).toBe(true)
    expect(window.localStorage.getItem(TUTORIAL_SEEN_KEY)).toBe("1")
    expect(videos().filter((video) => video.getAttribute("src"))).toEqual([videos()[0]])
    expect(play).toHaveBeenCalledTimes(1)
  })

  it("stays shut once seen, and replays from the first step on demand", async () => {
    window.localStorage.setItem(TUTORIAL_SEEN_KEY, "1")
    await openScreen()

    expect(dialog().open).toBe(false)
    expect(play).not.toHaveBeenCalled()

    document.querySelector<HTMLAnchorElement>(".duel-tutorial__opener")!.click()

    expect(dialog().open).toBe(true)
    expect(shownStep()).toBe(0)
  })

  it("steps forth and back, and closes after the last step", async () => {
    await openScreen()
    expect(back().hidden).toBe(true)

    next().click()
    expect(shownStep()).toBe(1)
    back().click()
    expect(shownStep()).toBe(0)

    for (let step = 0; step < 5; step++) next().click()
    expect(shownStep()).toBe(5)
    next().click()
    expect(dialog().open).toBe(false)
  })

  it("leaves the video to its controls when motion is reduced", async () => {
    document.documentElement.dataset.motion = "reduced"
    await openScreen()

    expect(play).not.toHaveBeenCalled()
    expect(videos()[0]!.controls).toBe(true)
  })

  it("keeps for a later visit while another dialog is open", async () => {
    await openScreen(`<div><dialog open></dialog>${markup}</div>`)

    expect(dialog().open).toBe(false)
    expect(window.localStorage.getItem(TUTORIAL_SEEN_KEY)).toBeNull()
  })
})

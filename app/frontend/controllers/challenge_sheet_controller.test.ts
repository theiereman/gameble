// @vitest-environment happy-dom
import { Application } from "@hotwired/stimulus"
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import lapsed from "../../../test/frontend_fixtures/challenge_sent_lapsed.html?raw"
import opponent from "../../../test/frontend_fixtures/challenge_sheet_war_opponent.html?raw"
import waiting from "../../../test/frontend_fixtures/challenge_sheet_waiting.html?raw"
import { dispatchGameble } from "../lib/events"
import { serverTemplate } from "../lib/server_html"
import { fakeTurbo } from "../test/fake_turbo"
import { mount } from "../test/mount"
import BottomSheetController from "./bottom_sheet_controller"
import ChallengeSheetController from "./challenge_sheet_controller"
import CountdownController from "./countdown_controller"

const markup = `
  <div data-controller="challenge-sheet">
    <form data-challenge-sheet-target="form" data-action="change->challenge-sheet#mode">
      <input type="radio" name="friend_token" value="away" data-reachable="false" data-challenge-sheet-target="friend">
      <input type="radio" name="mode" value="live">
      <input type="radio" name="mode" value="deferred" checked>
    </form>
  </div>`

const input = (selector: string) => document.querySelector<HTMLInputElement>(selector)!
const choose = (selector: string) => {
  input(selector).checked = true
  input(selector).dispatchEvent(new Event("change", { bubbles: true }))
}

describe("challenge sheet mode", () => {
  let application: Application

  beforeEach(async () => {
    document.body.replaceChildren(serverTemplate(markup).content)
    application = Application.start()
    application.register("challenge-sheet", ChallengeSheetController)
    await Promise.resolve()
  })

  afterEach(() => application.stop())

  it("closes an offline friend to a live duel and opens them to a deferred one", () => {
    choose('[value="away"]')
    choose('[value="live"]')

    expect(input('[value="away"]').disabled).toBe(true)
    expect(input('[value="away"]').checked).toBe(false)

    choose('[value="deferred"]')

    expect(input('[value="away"]').disabled).toBe(false)
  })
})

type Frame = HTMLElement & { reload: () => void }

describe("the sheet of a challenge sent, on the server markup", () => {
  const sheet = () => document.querySelector<HTMLDialogElement>("#challenge-friend-sheet")!
  const frame = () => document.querySelector<Frame>("#challenge-sent")!
  const form = () => document.querySelector<HTMLFormElement>("form.duel-challenge")!
  const closeButton = () => sheet().querySelector<HTMLButtonElement>(".modal__close")!
  const closed = () => new Promise((resolve) => setTimeout(resolve))
  let submit: ReturnType<typeof vi.fn<() => void>>

  beforeEach(async () => {
    Object.assign(fakeTurbo(), { navigator: {} })
    await mount(waiting, {
      "bottom-sheet": BottomSheetController,
      "challenge-sheet": ChallengeSheetController,
      countdown: CountdownController,
    })
    submit = vi.fn<() => void>()
    document.querySelector<HTMLFormElement>(".duel-sent__cancel form")!.requestSubmit = submit
  })

  it("cancels the pending challenge when the sheet is closed", async () => {
    expect(sheet().open).toBe(true)

    closeButton().click()
    await closed()

    expect(sheet().open).toBe(false)
    expect(submit).toHaveBeenCalledOnce()
  })

  it("reloads the waiting frame each time the duels change", () => {
    const reload = vi.fn()
    frame().reload = reload

    dispatchGameble("gameble:duels-updated", {})
    expect(frame().getAttribute("src")).toBe(frame().dataset.url)
    expect(reload).not.toHaveBeenCalled()

    dispatchGameble("gameble:duels-updated", {})
    expect(reload).toHaveBeenCalledOnce()
  })

  it("opens the form again from a challenge left unanswered", async () => {
    frame().replaceWith(serverTemplate(lapsed).content)
    await Promise.resolve()
    expect(form().hidden).toBe(true)

    document.querySelector<HTMLButtonElement>(".duel-sent__again button")!.click()

    expect(frame().hidden).toBe(true)
    expect(form().hidden).toBe(false)
  })
})

describe("the too-late line of a war duel, on the server markup", () => {
  const line = () => document.querySelector<HTMLElement>(".duel-challenge__too-late")!

  beforeEach(async () => {
    await mount(opponent, { "bottom-sheet": BottomSheetController, "challenge-sheet": ChallengeSheetController })
  })

  it("shows only for the modes the server named, and for the opponent it was computed for", () => {
    expect(line().hidden).toBe(true)

    choose('input[name="mode"][value="deferred"]')
    choose('input[name="days"][value="2"]')
    expect(line().hidden).toBe(false)

    choose('input[name="days"][value="1"]')
    expect(line().hidden).toBe(true)

    choose('input[name="days"][value="3"]')
    expect(line().hidden).toBe(false)
  })
})

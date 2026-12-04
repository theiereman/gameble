// @vitest-environment happy-dom
import { Application } from "@hotwired/stimulus"
import { afterEach, beforeEach, describe, expect, it } from "vitest"
import { serverTemplate } from "../lib/server_html"
import ChallengeSheetController from "./challenge_sheet_controller"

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

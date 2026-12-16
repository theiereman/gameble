import { beforeEach, describe, expect, it, vi } from "vitest"
import annonce from "../../../test/frontend_fixtures/annonce.html?raw"
import { dispatchGameble } from "../lib/events"
import { holdLiveRefresh } from "../lib/live_refresh_hold"
import { fakeTurbo } from "../test/fake_turbo"
import { mount } from "../test/mount"
import LiveRefreshController from "./live_refresh_controller"

let refresh: ReturnType<typeof vi.fn>

const dialog = () => document.querySelector<HTMLDialogElement>("dialog#annonce-unusual")!
const signal = () => dispatchGameble("gameble:listing-updated", {})
const tick = () => new Promise((resolve) => setTimeout(resolve))

function closeDialog() {
  dialog().removeAttribute("open")
  dialog().dispatchEvent(new Event("close"))
}

describe("the live refresh of a screen", () => {
  beforeEach(async () => {
    const turbo = fakeTurbo()
    refresh = vi.fn()
    Object.assign(turbo, { session: { drive: true, refresh }, navigator: {} })
    await mount(annonce, { "live-refresh": LiveRefreshController })
  })

  it("morphs the page in place, keeping the scroll, when the stream signals", () => {
    signal()

    expect(refresh).toHaveBeenCalledTimes(1)
    expect(refresh).toHaveBeenCalledWith(document.baseURI, { method: "morph", scroll: "preserve" })
  })

  it("waits while a dialog is open and refreshes once when it closes", () => {
    dialog().setAttribute("open", "")

    signal()
    expect(refresh).not.toHaveBeenCalled()

    closeDialog()
    expect(refresh).toHaveBeenCalledTimes(1)
  })

  it("waits while a field holds text that was not sent, and goes on when it is emptied", () => {
    const draft = document.createElement("input")
    draft.type = "text"
    document.querySelector("#annonce")!.append(draft)
    draft.value = "26000"

    signal()
    expect(refresh).not.toHaveBeenCalled()

    draft.value = ""
    draft.dispatchEvent(new Event("input", { bubbles: true }))
    expect(refresh).toHaveBeenCalledTimes(1)
  })

  it("does not wait for the text of a permanent field", () => {
    const permanent = document.querySelector<HTMLInputElement>("#annonce-maximum")!
    permanent.value = "26000"

    signal()

    expect(refresh).toHaveBeenCalledTimes(1)
  })

  it("does not wait for a field whose screen keeps its draft through the refresh", () => {
    const draft = document.createElement("textarea")
    draft.dataset.keepsDraft = ""
    document.querySelector("[data-controller~=live-refresh]")!.append(draft)
    draft.value = "half a sentence"

    signal()

    expect(refresh).toHaveBeenCalledTimes(1)
  })

  it("waits while a part of the screen holds the refresh back, and catches up when it lets go", async () => {
    const editing = document.querySelector("#annonce-form")!
    holdLiveRefresh(editing, true)

    signal()
    expect(refresh).not.toHaveBeenCalled()

    holdLiveRefresh(editing, false)
    await tick()
    expect(refresh).toHaveBeenCalledTimes(1)
  })

  it("waits for a form it is answering, whatever the answer, then catches up", () => {
    document.dispatchEvent(new Event("turbo:submit-start"))
    signal()
    expect(refresh).not.toHaveBeenCalled()

    const answer = new CustomEvent("turbo:submit-end", {
      detail: { success: false, fetchResponse: { header: () => "text/html" } },
    })
    document.dispatchEvent(answer)
    expect(refresh).toHaveBeenCalledTimes(1)
  })

  it("leaves a visit under way to land before it refreshes", () => {
    const turbo = window.Turbo
    Object.assign(turbo.navigator, { currentVisit: {} })

    signal()
    expect(refresh).not.toHaveBeenCalled()

    Object.assign(turbo.navigator, { currentVisit: undefined })
    document.dispatchEvent(new Event("turbo:load"))
    return tick().then(() => expect(refresh).toHaveBeenCalledTimes(1))
  })

  it("stops listening once its screen is gone", async () => {
    document.body.replaceChildren()
    await tick()

    signal()

    expect(refresh).not.toHaveBeenCalled()
  })
})

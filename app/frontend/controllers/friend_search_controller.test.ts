import { describe, expect, it, vi } from "vitest"
import addForm from "../../../test/frontend_fixtures/friend_add.html?raw"
import results from "../../../test/frontend_fixtures/friend_search_results.html?raw"
import { serverTemplate } from "../lib/server_html"
import { useFakeTimers } from "../test/fake_timers"
import { mount } from "../test/mount"
import FriendCodeFieldController from "./friend_code_field_controller"
import FriendSearchController from "./friend_search_controller"

const field = () => document.querySelector<HTMLInputElement>("#friend-search-field")!
const codeField = () => document.querySelector<HTMLInputElement>("[data-controller=friend-code-field]")!
const status = () => document.querySelector<HTMLElement>("[data-friend-search-target=status]")!

const mountForm = () =>
  mount(addForm, { "friend-search": FriendSearchController, "friend-code-field": FriendCodeFieldController })

function type(input: HTMLInputElement, value: string) {
  input.value = value
  input.dispatchEvent(new Event("input", { bubbles: true }))
}

describe("the add a friend form on the server markup", () => {
  it("searches by name once the typing pauses", async () => {
    useFakeTimers()
    await mountForm()
    const submit = vi.fn()
    field().form!.requestSubmit = submit

    type(field(), "sam")
    expect(submit).not.toHaveBeenCalled()

    vi.advanceTimersByTime(1000)
    expect(submit).toHaveBeenCalledOnce()
  })

  it("says what the loaded results hold", async () => {
    await mountForm()
    const frame = document.querySelector<HTMLElement>("turbo-frame#friend-search-results")!
    frame.replaceChildren(...serverTemplate(results).content.firstElementChild!.childNodes)

    frame.dispatchEvent(new CustomEvent("turbo:frame-load", { bubbles: true }))

    expect(status().textContent).toBe("1 player found")
  })

  it("uppercases the friend code and places the dash as it is typed", async () => {
    await mountForm()

    type(codeField(), "8f2dk9")

    expect(codeField().value).toBe("8F2D-K9")
  })
})

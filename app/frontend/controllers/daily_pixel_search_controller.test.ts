import { describe, expect, it, vi } from "vitest"
import field from "../../../test/frontend_fixtures/daily_pixel_answer_field.html?raw"
import results from "../../../test/frontend_fixtures/daily_pixel_suggestions.html?raw"
import { serverTemplate } from "../lib/server_html"
import { useFakeTimers } from "../test/fake_timers"
import { mount } from "../test/mount"
import DailyPixelSearchController from "./daily_pixel_search_controller"

const input = () => document.querySelector<HTMLInputElement>("#daily-pixel-field")!
const frame = () => document.querySelector<HTMLElement>("turbo-frame#daily-pixel-suggestions")!
const picks = () => [...document.querySelectorAll<HTMLButtonElement>("button.daily-pixel__pick")]
const status = () => document.querySelector<HTMLElement>("[data-daily-pixel-search-target=status]")!

const mountField = () => mount(field, { "daily-pixel-search": DailyPixelSearchController })

async function mountWithResults() {
  await mountField()
  frame().replaceChildren(...serverTemplate(results).content.firstElementChild!.childNodes)
  frame().dispatchEvent(new CustomEvent("turbo:frame-load", { bubbles: true }))
}

function press(target: HTMLElement, key: string) {
  target.dispatchEvent(new KeyboardEvent("keydown", { key, bubbles: true, cancelable: true }))
}

describe("the daily pixel answer field on the server markup", () => {
  it("searches once the typing pauses", async () => {
    useFakeTimers()
    await mountField()
    const submit = vi.fn()
    input().form!.requestSubmit = submit

    input().value = "ha"
    input().dispatchEvent(new Event("input", { bubbles: true }))
    expect(submit).not.toHaveBeenCalled()

    vi.advanceTimersByTime(1000)
    expect(submit).toHaveBeenCalledOnce()
  })

  it("says what the loaded suggestions hold", async () => {
    await mountWithResults()

    expect(status().textContent).toBe("2 games found")
  })

  it("moves between the field and the suggestions with the arrow keys", async () => {
    await mountWithResults()

    press(input(), "ArrowDown")
    expect(document.activeElement).toBe(picks()[0])

    press(picks()[0], "ArrowDown")
    expect(document.activeElement).toBe(picks()[1])

    press(picks()[1], "ArrowDown")
    expect(document.activeElement).toBe(picks()[1])

    press(picks()[1], "ArrowUp")
    expect(document.activeElement).toBe(picks()[0])

    press(picks()[0], "ArrowUp")
    expect(document.activeElement).toBe(input())
  })

  it("clears the field and the suggestions on Escape", async () => {
    await mountWithResults()
    const submit = vi.fn()
    input().form!.requestSubmit = submit
    input().value = "ha"

    press(input(), "Escape")

    expect(input().value).toBe("")
    expect(submit).toHaveBeenCalledOnce()
  })
})

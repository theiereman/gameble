// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest"
import screenHtml from "../../../test/frontend_fixtures/entrust_screen.html?raw"
import { useFakeTimers } from "../test/fake_timers"
import { mount } from "../test/mount"

const element = <T extends HTMLElement = HTMLElement>(selector: string) => document.querySelector<T>(selector)!
const toggle = (title: string) => element<HTMLButtonElement>(`[data-title="${title}"] .entrust-cell__toggle`)
const text = (selector: string) => element(selector).textContent?.replace(/\s+/g, " ").trim()

async function mountScreen() {
  useFakeTimers()
  await mount(screenHtml, "all")
  const submitted = vi.fn()
  element<HTMLFormElement>("#entrust-filter").requestSubmit = submitted
  return submitted
}

describe("the entrust screen on the server markup", () => {
  it("reloads the grid through its GET form a pause after the typing, and at once for a chip", async () => {
    const submitted = await mountScreen()
    const search = element<HTMLInputElement>("#entrust-search")
    search.value = "crown"
    search.dispatchEvent(new InputEvent("input", { bubbles: true }))
    await vi.advanceTimersByTimeAsync(249)
    expect(submitted).not.toHaveBeenCalled()
    await vi.advanceTimersByTimeAsync(1)
    expect(submitted).toHaveBeenCalledTimes(1)

    element<HTMLInputElement>("[data-copy-filters-target=doubles]").click()
    expect(submitted).toHaveBeenCalledTimes(2)
  })

  it("previews the ticked batch most valuable first and names the copy over the daily cap", async () => {
    await mountScreen()
    expect(element(".entrust-recap__over").hidden).toBe(true)

    for (const title of ["Golden Crown", "Green Hills", "Tin Soldier"]) toggle(title).click()
    await vi.advanceTimersByTimeAsync(10)

    const first = element(".entrust-recap__line")
    expect(first.textContent).toContain("Golden Crown")
    expect(first.dataset.state).toBe("stays")
    expect(element(".entrust-recap__over").hidden).toBe(false)
    expect(text(".entrust-recap__over")).toContain("Golden Crown")
    expect(text(".entrust-recap__over")).not.toContain("Tin Soldier")
    expect(text(".entrust-recap__total .picoin-amount__figure")).toBe("30")

    element("[data-title='Green Hills'] .stepper__button--more").click()
    await vi.advanceTimersByTimeAsync(10)

    expect(text(".entrust-recap__total .picoin-amount__figure")).toBe("50")
    expect(text("button[type=submit]")).toMatch(/validate \(3\)/i)
  })
})

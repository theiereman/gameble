import { describe, expect, it } from "vitest"
import screen from "../../../test/frontend_fixtures/entrust_screen.html?raw"
import { mount } from "../test/mount"
import CopyFiltersController from "./copy_filters_controller"
import EntrustController from "./entrust_controller"
import EntrustGridController from "./entrust_grid_controller"
import EntrustRecapController from "./entrust_recap_controller"
import EntrustResultController from "./entrust_result_controller"

// Stimulus connects the outlets in a later microtask than the controllers.
const settle = async () => {
  for (let turn = 0; turn < 5; turn++) await Promise.resolve()
}

async function mountScreen(html = screen) {
  await mount(html, {
    entrust: EntrustController,
    "entrust-grid": EntrustGridController,
    "entrust-recap": EntrustRecapController,
    "entrust-result": EntrustResultController,
    "copy-filters": CopyFiltersController,
  })
  await settle()
}

const cell = (title: string) =>
  document.querySelector<HTMLButtonElement>(`.entrust-cell__toggle[aria-label^="${title},"]`)!.closest("li")!
const toggle = (title: string) => cell(title).querySelector<HTMLButtonElement>(".entrust-cell__toggle")!
const stepper = (title: string) => cell(title).querySelector<HTMLElement>(".stepper")
const picked = () => document.querySelectorAll(".entrust-cell--picked")
const total = () => document.querySelector(".entrust-recap__total .picoin-amount__figure")!.textContent
const tabStops = () => document.querySelectorAll('.entrust-cell__toggle[tabindex="0"]')

async function click(element: HTMLElement) {
  element.click()
  await settle()
}

async function press(element: Element, key: string) {
  element.dispatchEvent(new KeyboardEvent("keydown", { key, bubbles: true, cancelable: true }))
  await settle()
}

describe("the entrust screen on the server's markup", () => {
  it("ticks an only copy without a stepper, and steps up to every free copy of another", async () => {
    await mountScreen(screen.replace('data-entrust-cap-left-value="500"', 'data-entrust-cap-left-value="12000"'))

    await click(toggle("Golden Crown"))
    expect(picked()).toHaveLength(1)
    expect(stepper("Golden Crown")).toBeNull()

    await click(toggle("Tin Soldier"))
    const more = stepper("Tin Soldier")!.querySelector<HTMLButtonElement>(".stepper__button--more")!
    await click(more)
    await click(more)

    expect(stepper("Tin Soldier")!.getAttribute("aria-valuenow")).toBe("3")
    expect(more.disabled).toBe(true)
    expect(total()).toBe("1,030")
  })

  it("changes a ticked cell's copies with plus and minus, and moves the one tab stop with the arrows", async () => {
    await mountScreen()
    await click(toggle("Tin Soldier"))
    const copies = () => stepper("Tin Soldier")!.getAttribute("aria-valuenow")

    await press(toggle("Tin Soldier"), "+")
    await press(toggle("Tin Soldier"), "+")
    expect(copies()).toBe("3")
    await press(toggle("Tin Soldier"), "-")
    expect(copies()).toBe("2")

    await press(toggle("Green Hills"), "+")
    expect(picked()).toHaveLength(1)

    await press(toggle("Tin Soldier"), "ArrowLeft")
    expect(tabStops()).toHaveLength(1)
    expect(document.activeElement).toBe(tabStops()[0])
  })

  it("says the daily cap is reached and refuses validation", async () => {
    await mountScreen(screen.replace('data-entrust-cap-left-value="500"', 'data-entrust-cap-left-value="0"'))

    await click(toggle("Tin Soldier"))

    expect(document.querySelector<HTMLElement>(".entrust-recap__full")!.hidden).toBe(false)
    expect(document.querySelector<HTMLButtonElement>("button[type=submit][disabled]")!.textContent).toContain("(0)")
  })
})

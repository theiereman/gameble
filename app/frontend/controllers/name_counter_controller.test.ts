import { describe, expect, it } from "vitest"
import field from "../../../test/frontend_fixtures/squad_name_field.html?raw"
import { mount } from "../test/mount"
import NameCounterController from "./name_counter_controller"

const input = () => document.querySelector<HTMLInputElement>("input")!
const count = () => document.querySelector<HTMLElement>("[data-name-counter-target=count]")!

async function type(value: string) {
  input().value = value
  input().dispatchEvent(new Event("input", { bubbles: true }))
}

describe("the squad name counter", () => {
  it("counts what is typed against the maximum and flags a name past it", async () => {
    await mount(field, { "name-counter": NameCounterController })
    const max = Number(
      document.querySelector<HTMLElement>("[data-name-counter-max-value]")!.dataset.nameCounterMaxValue,
    )

    await type("Garde")
    expect(count().textContent).toBe(`5 / ${max}`)
    expect(count().classList.contains("squad-form__counter--over")).toBe(false)

    await type("x".repeat(max + 1))
    expect(count().textContent).toBe(`${max + 1} / ${max}`)
    expect(count().classList.contains("squad-form__counter--over")).toBe(true)

    await type("x".repeat(max))
    expect(count().classList.contains("squad-form__counter--over")).toBe(false)
  })
})

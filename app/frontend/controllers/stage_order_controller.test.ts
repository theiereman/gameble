// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest"
import meHtml from "../../../test/frontend_fixtures/me_page.html?raw"
import { fakeFetch } from "../test/fake_fetch"
import { mount } from "../test/mount"
import StageOrderController from "./stage_order_controller"

const slots = () => [...document.querySelectorAll<HTMLElement>(".profile-stage__slot[data-stage-order-target=slot]")]
const placing = () => document.querySelector<HTMLElement>(".profile-stage__placing")!
const rank = (slot: HTMLElement) => [...slot.classList].find((name) => /^profile-stage__slot--\d+$/.test(name))

const pointer = (type: string, x: number) =>
  new PointerEvent(type, { bubbles: true, cancelable: true, pointerId: 1, isPrimary: true, button: 0, clientX: x })

// Two cards side by side, which happy-dom lays nowhere by itself.
async function mountStage() {
  document.documentElement.dataset.motion = "reduced"
  vi.stubGlobal("DOMMatrixReadOnly", class {})
  const { calls } = fakeFetch({})
  await mount(meHtml, { "stage-order": StageOrderController })
  slots().forEach((slot, index) => {
    for (const [property, value] of Object.entries({
      offsetLeft: index * 200,
      offsetTop: 0,
      offsetWidth: 100,
      offsetHeight: 100,
    }))
      Object.defineProperty(slot, property, { configurable: true, value })
  })
  return calls
}

describe("the stage's drag on the server markup", () => {
  it("puts a carried card back on Escape and saves nothing", async () => {
    const calls = await mountStage()
    const [first, second] = slots()

    first.dispatchEvent(pointer("pointerdown", 50))
    window.dispatchEvent(pointer("pointermove", 250))
    expect(first.dataset.dragging).toBe("")
    expect(rank(second)).toBe("profile-stage__slot--1")
    expect(placing().hidden).toBe(false)
    expect(placing().textContent).toBe("Place 2 of 2")

    window.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", cancelable: true }))

    expect(first.dataset.dragging).toBeUndefined()
    expect(rank(first)).toBe("profile-stage__slot--1")
    expect(rank(second)).toBe("profile-stage__slot--2")
    expect(placing().hidden).toBe(true)
    window.dispatchEvent(pointer("pointerup", 250))
    delete document.documentElement.dataset.motion
    expect(calls).toHaveLength(0)
  })
})

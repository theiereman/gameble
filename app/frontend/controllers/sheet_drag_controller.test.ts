// @vitest-environment happy-dom
import { beforeEach, describe, expect, it, vi } from "vitest"
import tutorial from "../../../test/frontend_fixtures/duel_tutorial.html?raw"
import { mount } from "../test/mount"
import BottomSheetController from "./bottom_sheet_controller"
import SheetDragController from "./sheet_drag_controller"

const sheet = () => document.querySelector<HTMLDialogElement>("dialog")!
const bar = () => sheet().querySelector<HTMLElement>(".modal__title")!

function finger(type: string, y: number, target: EventTarget = document, options: PointerEventInit = {}) {
  target.dispatchEvent(
    new PointerEvent(type, {
      bubbles: true,
      pointerId: 1,
      isPrimary: true,
      pointerType: "touch",
      clientY: y,
      ...options,
    }),
  )
}

function onScreen(phone: boolean) {
  vi.stubGlobal("matchMedia", () => ({ matches: phone, addEventListener() {}, removeEventListener() {} }))
}

beforeEach(async () => {
  onScreen(true)
  await mount(`<div data-controller="sheet-drag" data-action="pointerdown->sheet-drag#grab">${tutorial}</div>`, {
    "sheet-drag": SheetDragController,
    "bottom-sheet": BottomSheetController,
  })
  sheet().showModal()
  vi.spyOn(sheet(), "getBoundingClientRect").mockReturnValue(new DOMRect(0, 0, 390, 600))
})

describe("a sheet pulled by its bar", () => {
  it("follows the finger, then closes once pulled far enough", () => {
    finger("pointerdown", 100, bar())
    finger("pointermove", 160)
    expect(sheet().style.getPropertyValue("--sheet-drag")).toBe("60px")

    finger("pointerup", 240)
    expect(sheet().open).toBe(false)
    expect(sheet().style.getPropertyValue("--sheet-drag")).toBe("")
  })

  it("goes on down out of the screen before it closes, and comes back up when it asks first", async () => {
    let arrived = () => {}
    const finished = new Promise<void>((resolve) => (arrived = resolve))
    sheet().getAnimations = () => [{ transitionProperty: "translate", finished } as unknown as Animation]
    const asks = (event: Event) => event.stopImmediatePropagation()
    const close = sheet().querySelector(".modal__close")!
    close.addEventListener("click", asks, { capture: true, once: true })

    finger("pointerdown", 100, bar())
    finger("pointerup", 240)
    expect(sheet().open).toBe(true)
    expect(sheet().style.getPropertyValue("--sheet-drag")).toBe("100%")

    arrived()
    await vi.waitFor(() => expect(sheet().dataset.leaving).toBeUndefined())
    expect(sheet().open).toBe(true)
    expect(sheet().style.getPropertyValue("--sheet-drag")).toBe("")

    finger("pointerdown", 100, bar())
    finger("pointerup", 240)
    await vi.waitFor(() => expect(sheet().open).toBe(false))
  })

  it("goes back to its place when let go early or cancelled", () => {
    for (const end of ["pointerup", "pointercancel"]) {
      finger("pointerdown", 100, bar())
      finger("pointermove", 130)
      finger(end, 130)
      expect(sheet().open).toBe(true)
      expect(sheet().style.getPropertyValue("--sheet-drag")).toBe("")
      expect(sheet().dataset.dragging).toBeUndefined()
    }
  })

  it.each([
    ["by a mouse", () => bar(), { pointerType: "mouse" }, true],
    ["by its body", () => sheet().querySelector(".bottom-sheet__body")!, {}, true],
    ["by its close button", () => sheet().querySelector(".modal__close")!, {}, true],
    ["on a wide screen", () => bar(), {}, false],
  ])("is not pulled %s", (_, target, options, phone) => {
    onScreen(phone)
    finger("pointerdown", 100, target(), options)
    finger("pointerup", 400, document, options)
    expect(sheet().open).toBe(true)
  })

  it("stays when it has no close button of its own, or no handle", () => {
    for (const part of [".modal__close", ".modal__handle"]) {
      const removed = sheet().querySelector(part)!
      const place = removed.nextSibling
      const parent = removed.parentElement!
      removed.remove()
      finger("pointerdown", 100, bar())
      finger("pointerup", 400)
      expect(sheet().open).toBe(true)
      parent.insertBefore(removed, place)
    }
  })
})

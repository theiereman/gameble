// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from "vitest"
import { CardDrag, type Point } from "./duel_arena_drag"
import { boxOf, elementAt, pointOf } from "./duel_arena_turned"
import { onGameble } from "./events"

const hold = (upright: boolean) =>
  vi.spyOn(window, "matchMedia").mockReturnValue({ matches: upright } as MediaQueryList)
const measured = (left: number, top: number, width: number, height: number) => ({
  getBoundingClientRect: () => new DOMRect(left, top, width, height),
})
const centre = ({ left, top, width, height }: ReturnType<typeof boxOf>): Point => ({
  x: left + width / 2,
  y: top + height / 2,
})

afterEach(() => vi.restoreAllMocks())

describe("the board's measures", () => {
  it("are the browser's on a phone held sideways", () => {
    hold(false)
    expect(boxOf(measured(10, 20, 30, 40))).toEqual({ left: 10, top: 20, width: 30, height: 40 })
    expect(pointOf({ clientX: 5, clientY: 7 })).toEqual({ x: 5, y: 7 })
  })

  it("follow the board drawn on its side on a phone held upright", () => {
    hold(true)
    const first = boxOf(measured(200, 100, 90, 60))
    const nextAlongTheBoard = boxOf(measured(200, 180, 90, 60))
    const lowerOnTheBoard = boxOf(measured(50, 100, 90, 60))

    expect([first.width, first.height]).toEqual([60, 90])
    expect(nextAlongTheBoard.left - first.left).toBe(80)
    expect(nextAlongTheBoard.top).toBe(first.top)
    expect(lowerOnTheBoard.top - first.top).toBe(150)
    expect(pointOf({ clientX: 245, clientY: 130 })).toEqual(centre(first))
  })

  it.each([true, false])("find the element under the finger again (upright: %s)", (upright) => {
    hold(upright)
    const hit = vi.fn(() => document.body)
    document.elementFromPoint = hit
    expect(elementAt(pointOf({ clientX: 245, clientY: 130 }))).toBe(document.body)
    expect(hit).toHaveBeenCalledWith(245, 130)
  })
})

describe("a card dragged on a phone held upright", () => {
  it("moves along the board, and keeps the page from being pulled until it is let go", () => {
    hold(true)
    const held: boolean[] = []
    const stop = onGameble("gameble:touch-held", (detail) => held.push(detail.held))
    const card = document.createElement("button")
    const touch = (type: string, clientX: number, clientY: number) =>
      new PointerEvent(type, { pointerType: "touch", clientX, clientY })
    card.addEventListener(
      "pointerdown",
      (event) => void new CardDrag(event, { lift: () => {}, aim: () => {}, drop: () => {} }),
    )

    card.dispatchEvent(touch("pointerdown", 100, 100))
    window.dispatchEvent(touch("pointermove", 130, 150))
    expect(card.style.getPropertyValue("--drag-x")).toBe("50px")
    expect(card.style.getPropertyValue("--drag-y")).toBe("-30px")
    expect(held).toEqual([true])

    window.dispatchEvent(touch("pointerup", 130, 150))
    expect(held).toEqual([true, false])
    stop()
  })
})

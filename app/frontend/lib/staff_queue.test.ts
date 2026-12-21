// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import { serverTemplate } from "./server_html"
import { focusAfterDecision, rowIndexOf } from "./staff_queue"

function rows(count: number): HTMLElement[] {
  document.body.replaceChildren(
    serverTemplate(`<p id="title"></p>${"<li><button></button></li>".repeat(count)}`).content,
  )
  return [...document.querySelectorAll<HTMLElement>("li")]
}

describe("focusAfterDecision", () => {
  it("lands on the action of the row that took the decided row's place", () => {
    const list = rows(3)
    expect(focusAfterDecision(list, 1, document.getElementById("title")!)).toBe(list[1].querySelector("button"))
  })

  it("lands on the last row when the decided one was last", () => {
    const list = rows(2)
    expect(focusAfterDecision(list, 5, document.getElementById("title")!)).toBe(list[1].querySelector("button"))
  })

  it("lands on the title when no row is left", () => {
    rows(0)
    const title = document.getElementById("title")!
    expect(focusAfterDecision([], 0, title)).toBe(title)
  })
})

describe("rowIndexOf", () => {
  it("finds the row holding the origin of an event", () => {
    const list = rows(2)
    expect(rowIndexOf(list, list[1].querySelector("button"))).toBe(1)
    expect(rowIndexOf(list, document.body)).toBe(-1)
  })
})

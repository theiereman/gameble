// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import { writeKeyLabel } from "./key_label"

const button = () => document.querySelector("button")!

function show(words: string): void {
  const [key, window, text] = ["button", "span", "span"].map((name) => document.createElement(name))
  window!.className = "key-label"
  text!.className = "key-label__words"
  text!.textContent = words
  window!.append(text!)
  key!.append(window!)
  document.body.replaceChildren(key!)
}

describe("writeKeyLabel", () => {
  it.each([
    ["new words", "Export", "Preparing…"],
    ["the first words of an empty key", "", "Export"],
    ["the same words", "Export", "Export"],
  ])("writes %s at once", (_case, former, next) => {
    show(former)

    writeKeyLabel(button(), next)
    expect(button().textContent).toBe(next)
  })
})

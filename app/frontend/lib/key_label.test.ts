// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it } from "vitest"
import { rollBetween, writeKeyLabel } from "./key_label"

const button = () => document.querySelector("button")!
const label = () => document.querySelector<HTMLElement>(".key-label")!

function show(words: string): void {
  const [key, window, text] = ["button", "span", "span"].map((name) => document.createElement(name))
  window!.className = "key-label"
  text!.className = "key-label__words"
  text!.textContent = words
  window!.append(text!)
  key!.append(window!)
  document.body.replaceChildren(key!)
}

describe("rollBetween", () => {
  it.each([
    ["Validate (3)", "Validate (4)", 10, 11, "3", "4"],
    ["Validate (18)", "Validate (21)", 10, 12, "18", "21"],
    ["Validate (9)", "Validate (10)", 0, 13, "Validate (9)", "Validate (10)"],
    ["Skip", "Open the next one", 0, 17, "Skip", "Open the next one"],
  ])("from %s to %s, only what differs rolls", (former, next, start, end, leaving, arriving) => {
    const roll = rollBetween(former, next)

    expect([roll.start, roll.end]).toEqual([start, end])
    expect([roll.leaving.trim(), roll.arriving.trim()]).toEqual([leaving, arriving])
    expect([roll.leaving.length, roll.arriving.length]).toEqual([former.length, next.length])
  })
})

describe("writeKeyLabel", () => {
  beforeEach(() => {
    document.documentElement.dataset.motion = "full"
  })

  afterEach(() => {
    delete document.documentElement.dataset.motion
  })

  it("writes the new words at once and lets the old ones leave until the roll ends", () => {
    show("Export")

    writeKeyLabel(button(), "Preparing…")
    expect(button().textContent).toBe("Preparing…")
    expect(label().dataset.leaving).toBe("Export")

    label().dispatchEvent(new Event("animationend"))
    expect(label().dataset.leaving).toBeUndefined()
  })

  it.each([
    ["the same words", "Export", "full"],
    ["the first words of an empty key", "", "full"],
    ["reduced motion", "Preparing…", "reduced"],
  ])("rolls nothing for %s", (_case, words, motion) => {
    document.documentElement.dataset.motion = motion
    show(words)

    writeKeyLabel(button(), "Export")
    expect(button().textContent).toBe("Export")
    expect(label().dataset.leaving).toBeUndefined()
  })
})

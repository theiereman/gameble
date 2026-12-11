import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { settler } from "./settler"

describe("settler", () => {
  beforeEach(() => vi.useFakeTimers())
  afterEach(() => vi.useRealTimers())

  it("runs only the last action once the delay has passed without another", () => {
    const settle = settler(200)
    const ran: string[] = []
    settle(() => ran.push("first"))
    vi.advanceTimersByTime(150)
    settle(() => ran.push("second"))
    vi.advanceTimersByTime(199)
    expect(ran).toEqual([])
    vi.advanceTimersByTime(1)
    expect(ran).toEqual(["second"])
  })

  it("runs at once on a wait of zero and drops what was pending", () => {
    const settle = settler(200)
    const ran: string[] = []
    settle(() => ran.push("pointer"))
    settle(() => ran.push("keyboard"), 0)
    vi.advanceTimersByTime(500)
    expect(ran).toEqual(["keyboard"])
  })
})

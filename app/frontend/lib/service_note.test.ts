import { describe, expect, it } from "vitest"
import { MAX_JITTER_MS, nextWindowStart, refreshDelay } from "./service_note"

const utc = (hour: number, minute = 0): number => Date.UTC(2026, 11, 16, hour, minute)

describe("the next window", () => {
  it.each([
    [utc(0), utc(6)],
    [utc(11, 59), utc(12)],
    [utc(18), utc(24)],
  ])("after %i starts at %i", (now, start) => {
    expect(nextWindowStart(now)).toBe(start)
  })

  it("is asked for within the jitter after it starts", () => {
    expect(refreshDelay(utc(11, 59), 0)).toBe(60_000)
    expect(refreshDelay(utc(11, 59), 0.5)).toBe(60_000 + MAX_JITTER_MS / 2)
  })
})

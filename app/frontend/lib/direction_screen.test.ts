import { describe, expect, it } from "vitest"
import {
  LONG_ABSENCE_MS,
  MAX_JITTER_MS,
  WINDOW_MS,
  nextWindowStart,
  refreshDelay,
  returnedAfterLongAbsence,
  reveal,
} from "./direction_screen"

const utc = (hour: number, minute = 0, second = 0): number => Date.UTC(2026, 11, 16, hour, minute, second)

describe("the next window boundary", () => {
  it.each([
    [utc(0), utc(6)],
    [utc(5, 59, 59), utc(6)],
    [utc(6), utc(12)],
    [utc(17, 30), utc(18)],
    [utc(23, 59, 59), Date.UTC(2026, 11, 17)],
  ])("after %i comes %i", (now, boundary) => {
    expect(nextWindowStart(now)).toBe(boundary)
  })

  it("is always a multiple of the window", () => {
    expect(nextWindowStart(utc(13, 7)) % WINDOW_MS).toBe(0)
  })
})

describe("the delay before asking for the new message", () => {
  it("is the time left plus a share of the jitter", () => {
    expect(refreshDelay(utc(11, 59, 30), 0)).toBe(30_000)
    expect(refreshDelay(utc(11, 59, 30), 0.5)).toBe(30_000 + MAX_JITTER_MS / 2)
  })

  it("never exceeds the jitter past the boundary", () => {
    expect(refreshDelay(utc(11, 59, 30), 0.999999)).toBeLessThan(30_000 + MAX_JITTER_MS)
  })

  it("waits a whole window from the boundary itself", () => {
    expect(refreshDelay(utc(12), 0)).toBe(WINDOW_MS)
  })
})

describe("coming back to the tab", () => {
  it("thickens the interference only after more than ten minutes", () => {
    expect(returnedAfterLongAbsence(LONG_ABSENCE_MS)).toBe(false)
    expect(returnedAfterLongAbsence(LONG_ABSENCE_MS + 1)).toBe(true)
  })
})

describe("the typed reveal", () => {
  it("starts with nothing and ends with every line", () => {
    expect(reveal(0, 4)).toEqual({ lines: 0, fraction: 0 })
    expect(reveal(1, 4)).toEqual({ lines: 4, fraction: 0 })
  })

  it("shows whole lines and a share of the next", () => {
    expect(reveal(0.375, 4)).toEqual({ lines: 1, fraction: 0.5 })
  })

  it("stays inside the text for progress out of range", () => {
    expect(reveal(-1, 3)).toEqual({ lines: 0, fraction: 0 })
    expect(reveal(2, 3)).toEqual({ lines: 3, fraction: 0 })
  })
})

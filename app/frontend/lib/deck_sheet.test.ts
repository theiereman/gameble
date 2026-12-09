import { describe, expect, it } from "vitest"
import { radarPoints, scalesOf } from "./deck_sheet"
import { averageStats } from "./deck_stats"

const reference = { attack: 5, defence: 3, cost: 9 }

describe("deck sheet", () => {
  it("fills a gauge at the best card the catalogue allows, and a lower riposte is the better one", () => {
    const scales = scalesOf(reference)
    expect(scales.hit.max).toBeCloseTo(10 / 13)
    expect(scales.damage.max).toBeCloseTo((10 / 13) * 7)
    expect(scales.dodge.max).toBeCloseTo(0.5)
    expect(scales.riposte.max).toBeCloseTo(0.75 * 4)
    expect(scales.riposte.better).toBe(-1)
  })

  it("draws the four axes of the radar, an empty figure at the inner ring", () => {
    const scales = scalesOf(reference)
    const empty = { ...averageStats(reference), hit: 0, damage: 0, dodge: 0, defence: 0 }
    expect(radarPoints(averageStats(reference), scales).split(" ")).toHaveLength(4)
    expect(radarPoints(empty, scales).split(" ")[0]).toBe("192.0,136.0")
  })
})

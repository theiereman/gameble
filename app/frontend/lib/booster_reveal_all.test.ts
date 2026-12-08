import { afterEach, beforeEach, describe, expect, it, vi } from "vitest"
import { cardStored, revealEnded, revealMarked, revealStarted, storeEnded, storeStarted } from "./booster"
import { dealt } from "./booster_fixtures"
import { PHONE_ALL_PACE, STORE_MS } from "./booster_motion"
import { RevealAll, type RevealAllHost } from "./booster_reveal_all"
import type { Rarity } from "./card_types"
import { screenTimers } from "./screen_timers"

const REVEAL = 400

function playOnPhone(tiers: Rarity[]) {
  let state = dealt(tiers, { layout: "phone" })
  const timers = screenTimers()
  const log: string[] = []
  const stamp = (line: string) => log.push(`${Date.now()} ${line}`)
  const apply: RevealAllHost["apply"] = (transition) => (state = transition(state))
  const host = {
    current: () => state,
    timers: () => timers,
    apply,
    announce: (text: string) => stamp(text),
    summary: "%{n} revealed",
    summaryTier: "%{rarity}",
    delimiter: ",",
    rarityNames: () => ({ common: "", uncommon: "", rare: "", epic: "", legendary: "" }),
    reveal: async (index: number, fromAll: boolean, options: { pace?: number }) => {
      apply((s) => revealStarted(s, index, fromAll))
      stamp(`reveal ${index} at pace ${options.pace}`)
      await timers.wait(REVEAL)
      apply((s) => revealEnded(revealMarked(s, index, Date.now()), index, fromAll))
    },
    store: async (index: number, fromAll: boolean) => {
      const before = state
      if (apply((s) => storeStarted(s, index, fromAll, Date.now())) === before) return stamp(`refused ${index}`)
      stamp(`store ${index}`)
      await timers.wait(STORE_MS)
      apply((s) => storeEnded(cardStored(s, index), fromAll))
    },
    whenIdle: () => stamp("idle"),
  } as unknown as RevealAllHost
  return { run: new RevealAll(host).run(), log, state: () => state }
}

describe("RevealAll on a phone", () => {
  beforeEach(() => {
    vi.useFakeTimers()
    vi.setSystemTime(0)
  })
  afterEach(() => vi.useRealTimers())

  it("turns each card alone on top at a brisk pace, the next one turning while it flies to the tray", async () => {
    const play = playOnPhone(["common", "epic", "common"])
    await vi.runAllTimersAsync()
    await play.run
    expect(play.log).toEqual([
      `0 reveal 0 at pace ${PHONE_ALL_PACE}`,
      `${REVEAL} store 0`,
      `${REVEAL} reveal 1 at pace ${PHONE_ALL_PACE}`,
      `${2 * REVEAL} store 1`,
      `${2 * REVEAL} reveal 2 at pace ${PHONE_ALL_PACE}`,
      `${3 * REVEAL} store 2`,
      `${3 * REVEAL + STORE_MS} 3 revealed`,
      `${3 * REVEAL + STORE_MS} idle`,
    ])
    expect(play.state()).toMatchObject({ status: "complete", revealingAll: false, lockDepth: 0 })
  })
})

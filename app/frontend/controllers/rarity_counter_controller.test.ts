// @vitest-environment happy-dom
import { describe, expect, it, vi } from "vitest"
import counterHtml from "../../../test/frontend_fixtures/rarity_counter.html?raw"
import { dispatchGameble } from "../lib/events"
import { fakeFetch } from "../test/fake_fetch"
import { fakeTurbo } from "../test/fake_turbo"
import { mount } from "../test/mount"
import RarityCounterController from "./rarity_counter_controller"

const STREAM = '<turbo-stream action="replace" target="rarity-legend"></turbo-stream>'
const settled = () => new Promise((resolve) => setTimeout(resolve, 5))

describe("the top bar's rarity counter on the server markup", () => {
  it("reads the legend again once an opening's reveal ends, and only then", async () => {
    const { calls } = fakeFetch({
      "GET /en/rarity-legend": { headers: { "Content-Type": "text/vnd.turbo-stream.html" }, body: STREAM },
    })
    const turbo = fakeTurbo()
    await mount(counterHtml, { "rarity-counter": RarityCounterController })

    dispatchGameble("gameble:opening-revealing", { revealing: false })
    dispatchGameble("gameble:opening-revealing", { revealing: true })
    await settled()
    expect(calls).toHaveLength(0)

    dispatchGameble("gameble:opening-revealing", { revealing: false })
    await vi.waitFor(() => expect(turbo.renderStreamMessage).toHaveBeenCalledExactlyOnceWith(STREAM))
    expect(calls).toHaveLength(1)
  })
})

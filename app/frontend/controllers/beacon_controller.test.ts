import { describe, expect, it } from "vitest"
import beacon from "../../../test/frontend_fixtures/trade_seen_beacon.html?raw"
import { fakeFetch } from "../test/fake_fetch"
import { mount } from "../test/mount"
import BeaconController from "./beacon_controller"

const mountBeacon = () => mount(beacon, { beacon: BeaconController })

describe("the beacon of an answered trade's board", () => {
  it("posts the view once, with the page's CSRF token", async () => {
    const { calls } = fakeFetch({ "POST /en/trades/TOKEN/seen": { status: 204 } })

    await mountBeacon()

    expect(calls.map((call) => [call.method, new URL(call.url).pathname])).toEqual([["POST", "/en/trades/TOKEN/seen"]])
    expect(calls[0].headers.get("X-CSRF-Token")).toBe("test-csrf-token")
  })

  it("posts nothing from a Turbo preview of the page", async () => {
    document.documentElement.setAttribute("data-turbo-preview", "")
    const { calls } = fakeFetch({})

    await mountBeacon()

    expect(calls).toEqual([])
    document.documentElement.removeAttribute("data-turbo-preview")
  })
})

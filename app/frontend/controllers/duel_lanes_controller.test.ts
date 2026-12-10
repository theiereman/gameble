// @vitest-environment happy-dom
import { afterEach, describe, expect, it } from "vitest"
import boardHtml from "../../../test/frontend_fixtures/lanes_board.html?raw"
import { mount, stopMounted } from "../test/mount"
import DuelLanesController from "./duel_lanes_controller"

const places = (selector: string) =>
  Array.from(document.querySelectorAll<HTMLElement>(`${selector} .lanes-card`)).map((card) => [
    card.style.getPropertyValue("--lane-card-rank"),
    card.style.getPropertyValue("--lane-card-count"),
  ])

describe("the lanes board on the server markup", () => {
  afterEach(stopMounted)

  it("places each lane card by its rank among its side's cards", async () => {
    await mount(boardHtml, { "duel-lanes": DuelLanesController })

    expect(places(".lanes-lane__side--mine")).toEqual([
      ["1", "1"],
      ["1", "1"],
    ])
    expect(places(".lanes-player__hand")).toEqual(Array(4).fill(["", ""]))
  })
})

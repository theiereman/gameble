// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import editorHtml from "../../../test/frontend_fixtures/arena_deck_editor.html?raw"
import { mount } from "../test/mount"
import ArenaDeckController from "./arena_deck_controller"

const boxes = () => [...document.querySelectorAll<HTMLInputElement>("input[name='card_ids[]']")]
const locked = () => document.querySelector<HTMLInputElement>(".arena-pick--locked input")!
const spare = () => boxes().find((box) => !box.checked && box !== locked())!
const count = () => document.querySelector("[data-arena-deck-target=count]")!.textContent

describe("the season deck editor on the server markup", () => {
  it("stops at fifteen games, frees a pick when one is dropped, and keeps unowned games locked", async () => {
    await mount(editorHtml, { "arena-deck": ArenaDeckController })
    const free = spare()
    expect([count(), free.disabled, locked().disabled]).toEqual(["15", true, true])

    boxes()
      .find((box) => box.checked)!
      .click()

    expect([count(), free.disabled, locked().disabled]).toEqual(["14", false, true])

    free.click()

    expect(count()).toBe("15")
    expect(
      boxes()
        .filter((box) => !box.checked)
        .every((box) => box.disabled),
    ).toBe(true)
  })
})

import { beforeEach, describe, expect, it, vi } from "vitest"
import editor from "../../../test/frontend_fixtures/custom_set_editor.html?raw"
import games from "../../../test/frontend_fixtures/custom_set_games.html?raw"
import { useFakeTimers } from "../test/fake_timers"
import { mount } from "../test/mount"
import CustomSetEditorController from "./custom_set_editor_controller"

const dialog = () => document.querySelector<HTMLDialogElement>("dialog#custom-set-editor")!
const discardDialog = () => document.querySelector<HTMLDialogElement>("dialog#custom-set-discard")!
const frame = () => document.querySelector<HTMLElement>("#custom-set-games")!
const nameField = () => document.querySelector<HTMLInputElement>("#custom-set-name")!
const search = () => document.querySelector<HTMLInputElement>("#custom-set-search")!
const picks = () =>
  Array.from(document.querySelectorAll<HTMLInputElement>('.custom-set-editor__inputs input[name="games[]"]')).map(
    (input) => input.value,
  )
const text = (selector: string) => document.querySelector(selector)?.textContent?.trim()
const toggle = (title: string) =>
  Array.from(document.querySelectorAll<HTMLButtonElement>(".custom-set-game__toggle")).find((button) =>
    button.getAttribute("aria-label")?.startsWith(`${title},`),
  )!
const settle = async () => {
  for (let turn = 0; turn < 5; turn++) await Promise.resolve()
}

function loadGames() {
  const template = document.createElement("template")
  template.innerHTML = games
  frame().innerHTML = template.content.firstElementChild!.innerHTML
}

function type(field: HTMLInputElement, value: string) {
  field.value = value
  field.dispatchEvent(new Event("input", { bubbles: true }))
}

async function openEditor() {
  dialog().showModal()
  loadGames()
  await Promise.resolve()
}

describe("the custom set editor", () => {
  beforeEach(async () => {
    useFakeTimers()
    await mount(editor, { "custom-set-editor": CustomSetEditorController })
    await openEditor()
  })

  it("starts from the set: its name counted, its games picked in order, the loaded games marked", () => {
    expect(text("#custom-set-name-count")).toBe("11 / 40")
    expect(picks()).toEqual(["portal", "tin-soldier", "blue-depths"])
    expect(text('[data-custom-set-editor-target="count"]')).toBe("3 games")
    expect(toggle("Portal").getAttribute("aria-pressed")).toBe("true")
    expect(toggle("Portal").getAttribute("aria-label")).toBe("Portal, owned, in the set")
    expect(toggle("Green Hills").getAttribute("aria-pressed")).toBe("false")
  })

  it("makes one game of the grid a tab stop", () => {
    const stops = Array.from(document.querySelectorAll<HTMLElement>(".custom-set-game__toggle")).filter(
      (button) => button.tabIndex === 0,
    )

    expect(stops).toHaveLength(1)
  })

  it("counts the name as it is typed", () => {
    nameField().value = "Jeux du soir"
    nameField().dispatchEvent(new Event("input", { bubbles: true }))

    expect(text("#custom-set-name-count")).toBe("12 / 40")
  })

  it("picks and unpicks a game, the form carrying the picks in the order they were made", () => {
    toggle("Green Hills").click()
    expect(picks()).toEqual(["portal", "tin-soldier", "blue-depths", "green-hills"])
    expect(text('[data-custom-set-editor-target="count"]')).toBe("4 games")
    expect(text('[data-custom-set-editor-target="pickedChip"]')).toBe("Selected · 4")
    expect(toggle("Green Hills").getAttribute("aria-pressed")).toBe("true")

    toggle("Tin Soldier").click()
    expect(picks()).toEqual(["portal", "blue-depths", "green-hills"])
    expect(toggle("Tin Soldier").getAttribute("aria-pressed")).toBe("false")
  })

  it("refuses a game over the limit, flashes it and says so, until one is taken out", () => {
    dialog().setAttribute("data-custom-set-editor-max-value", "3")
    toggle("Green Hills").click()

    expect(picks()).toEqual(["portal", "tin-soldier", "blue-depths"])
    expect(toggle("Green Hills").getAttribute("aria-pressed")).toBe("false")
    expect(toggle("Green Hills").closest(".custom-set-game")?.classList.contains("custom-set-game--refused")).toBe(true)
    expect(text("#custom-set-editor-refusal")).toBe("50 GAMES AT MOST · Remove a game to add another.")

    toggle("Portal").click()
    expect(text("#custom-set-editor-refusal")).toBe("")
  })

  it("reloads the games frame once the typing pauses, and at once on a chip", () => {
    type(search(), "Se")
    type(search(), "Seed")
    vi.advanceTimersByTime(200)
    expect(frame().getAttribute("src")).toBe("/en/library/custom-sets/games")

    vi.advanceTimersByTime(60)
    expect(frame().getAttribute("src")).toBe("/en/library/custom-sets/games?q=Seed")

    const missing = document.querySelector<HTMLInputElement>('input[name="custom-set-state"][value="owned"]')!
    missing.checked = true
    missing.dispatchEvent(new Event("change", { bubbles: true }))
    expect(frame().getAttribute("src")).toContain("state=owned")
  })

  it("moves the focus along the grid with the arrow keys", () => {
    const first = document.querySelector<HTMLElement>(".custom-set-game__toggle")!
    first.focus()

    first.dispatchEvent(new KeyboardEvent("keydown", { key: "ArrowRight", bubbles: true, cancelable: true }))

    expect(document.activeElement).not.toBe(first)
    expect(document.activeElement?.classList.contains("custom-set-game__toggle")).toBe(true)
    expect((document.activeElement as HTMLElement).tabIndex).toBe(0)
    expect(first.tabIndex).toBe(-1)
  })

  it("joins a next page of games to the one grid and takes the focus the link had", async () => {
    const grid = document.querySelector<HTMLElement>("ul.custom-set-editor__grid")!
    const before = grid.children.length
    const page = document.createElement("ul")
    page.setAttribute("data-custom-set-editor-target", "page")
    page.innerHTML = grid.children[0].outerHTML.replace('data-key="portal"', 'data-key="next-game"')
    ;(document.activeElement as HTMLElement | null)?.blur()

    frame().append(page)
    await settle()

    expect(document.querySelectorAll("ul.custom-set-editor__grid")).toHaveLength(1)
    expect(grid.children.length).toBe(before + 1)
    expect(page.isConnected).toBe(false)
    expect(document.activeElement?.closest(".custom-set-game")?.getAttribute("data-key")).toBe("next-game")
  })
})

describe("closing the custom set editor", () => {
  beforeEach(async () => {
    useFakeTimers()
    await mount(editor, { "custom-set-editor": CustomSetEditorController })
    await openEditor()
  })

  function change() {
    nameField().value = "Autre chose"
    toggle("Green Hills").click()
    type(search(), "Seed")
  }

  it("closes at once when nothing changed", () => {
    document.querySelector<HTMLElement>('[data-action="custom-set-editor#requestClose"]')!.click()

    expect(dialog().open).toBe(false)
    expect(discardDialog().open).toBe(false)
  })

  it("asks before leaving unsaved changes, and keeps them when the player goes on editing", () => {
    change()

    document.querySelector<HTMLElement>('[data-action="custom-set-editor#requestClose"]')!.click()
    expect(discardDialog().open).toBe(true)
    expect(dialog().open).toBe(true)

    discardDialog().close()
    expect(dialog().open).toBe(true)
    expect(nameField().value).toBe("Autre chose")
    expect(picks()).toContain("green-hills")
  })

  it("asks as well when Escape is pressed, instead of closing", () => {
    change()
    const escape = new Event("cancel", { cancelable: true })

    dialog().dispatchEvent(escape)

    expect(escape.defaultPrevented).toBe(true)
    expect(discardDialog().open).toBe(true)
  })

  it("asks when the backdrop is clicked", () => {
    change()

    dialog().dispatchEvent(new MouseEvent("click", { bubbles: true }))

    expect(discardDialog().open).toBe(true)
  })

  it("leaves without saving: the editor is back to the set when it opens again", () => {
    change()
    vi.advanceTimersByTime(300)
    document.querySelector<HTMLElement>('[data-action="custom-set-editor#requestClose"]')!.click()

    document.querySelector<HTMLElement>('[data-action="custom-set-editor#discard"]')!.click()

    expect(dialog().open).toBe(false)
    expect(discardDialog().open).toBe(false)
    expect(nameField().value).toBe("Mes favoris")
    expect(text("#custom-set-name-count")).toBe("11 / 40")
    expect(search().value).toBe("")
    expect(picks()).toEqual(["portal", "tin-soldier", "blue-depths"])
    expect(text('[data-custom-set-editor-target="count"]')).toBe("3 games")
    expect(toggle("Green Hills").getAttribute("aria-pressed")).toBe("false")
    expect(frame().getAttribute("src")).toBe("/en/library/custom-sets/games")
  })

  it("discards on Cancel, which closes the editor", () => {
    change()

    document.querySelector<HTMLElement>('[data-action="dialog#close"]')!.click()
    dialog().dispatchEvent(new Event("close"))

    expect(nameField().value).toBe("Mes favoris")
    expect(picks()).toEqual(["portal", "tin-soldier", "blue-depths"])
  })
})

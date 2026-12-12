import { beforeEach, describe, expect, it, vi } from "vitest"
import confirmDialog from "../../../test/frontend_fixtures/confirm_dialog.html?raw"
import editor from "../../../test/frontend_fixtures/roadmap_editor.html?raw"
import { useFakeTimers } from "../test/fake_timers"
import { mount } from "../test/mount"
import RoadmapEditorController from "./roadmap_editor_controller"

const MILESTONES = "[data-roadmap-list=milestone] > [data-roadmap-row=milestone]"

const form = () => document.querySelector<HTMLFormElement>("form.roadmap-editor")!
const milestones = () => Array.from(document.querySelectorAll<HTMLElement>(MILESTONES))
const wordings = () => milestones().map((row) => wording(row).value)
const wording = (row: HTMLElement) => row.querySelector<HTMLInputElement>("input[name$='[wording_en]']")!
const button = (row: HTMLElement, action: string) =>
  row.querySelector<HTMLButtonElement>(`:scope > .roadmap-row__actions [data-action$='#${action}']`)!
const moveButton = (row: HTMLElement, direction: string) =>
  row.querySelector<HTMLButtonElement>(`:scope > .roadmap-row__actions [data-roadmap-move='${direction}']`)!
const stories = () => document.querySelectorAll("[data-roadmap-list=story] > [data-roadmap-row=story]")
const addMilestone = () => document.querySelector<HTMLButtonElement>("[data-action$='#addMilestone']")!
const previews = vi.fn<(submitter?: HTMLElement | null) => void>()

// Stimulus binds a new row's actions once it has seen the row appear.
async function add(button: HTMLButtonElement) {
  button.click()
  await vi.advanceTimersByTimeAsync(0)
}

async function answer(value: "confirm" | "cancel") {
  document.querySelector<HTMLDialogElement>("#confirm-dialog")!.close(value)
  await Promise.resolve()
  await Promise.resolve()
}

describe("the roadmap editor on the server's markup", () => {
  beforeEach(async () => {
    useFakeTimers()
    await mount(editor + confirmDialog, { "roadmap-editor": RoadmapEditorController })
    previews.mockReset()
    form().requestSubmit = previews
  })

  it("adds a milestone and a story under fresh keys, the first field focused, and asks for a preview", async () => {
    await add(addMilestone())

    const fresh = milestones()[2]
    expect(fresh.dataset.key).toBe("new-1")
    expect(wording(fresh).name).toBe("milestones[new-1][wording_en]")
    expect(fresh.contains(document.activeElement)).toBe(true)

    await add(fresh.querySelector<HTMLButtonElement>("[data-action$='#addStory']")!)

    const story = fresh.querySelector<HTMLElement>("[data-roadmap-row=story]")!
    expect(story.dataset.key).toBe("new-2")
    expect(wording(story).name).toBe("milestones[new-1][stories][new-2][wording_en]")
    expect(story.contains(document.activeElement)).toBe(true)

    vi.advanceTimersByTime(1000)
    expect(previews).toHaveBeenCalledExactlyOnceWith(
      document.querySelector("[data-roadmap-editor-target=previewButton]"),
    )
  })

  it("moves a milestone up to the top, where moving up is refused and the focus goes to moving down", async () => {
    await add(addMilestone())
    const fresh = milestones()[2]
    wording(fresh).value = "Launch"

    moveButton(fresh, "up").click()
    expect(wordings()).toEqual(["Step alpha", "Launch", "Step beta"])
    expect(document.activeElement).toBe(moveButton(fresh, "up"))

    moveButton(fresh, "up").click()
    expect(wordings()).toEqual(["Launch", "Step alpha", "Step beta"])
    expect(moveButton(fresh, "up").disabled).toBe(true)
    expect(document.activeElement).toBe(moveButton(fresh, "down"))
  })

  it("removes a row only once the removal is confirmed", async () => {
    const story = () => stories()[0] as HTMLElement

    button(story(), "remove").click()
    expect(document.querySelector("[data-confirm-message]")!.textContent).toContain("Remove this story?")
    await answer("cancel")
    expect(stories()).toHaveLength(1)

    button(story(), "remove").click()
    await answer("confirm")
    expect(stories()).toHaveLength(0)
    expect(document.activeElement?.getAttribute("data-action")).toBe("roadmap-editor#addStory")
  })
})

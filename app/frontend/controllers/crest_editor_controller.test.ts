import { describe, expect, it, vi } from "vitest"
import editor from "../../../test/frontend_fixtures/crest_editor.html?raw"
import { serverTemplate } from "../lib/server_html"
import { mount } from "../test/mount"
import CrestEditorController from "./crest_editor_controller"

const mountEditor = () => mount(editor, { "crest-editor": CrestEditorController })

const pick = (field: string, key: string) => {
  const input = document.querySelector<HTMLInputElement>(`input[name="crest[${field}]"][value="${key}"]`)!
  input.checked = true
  input.dispatchEvent(new Event("change", { bubbles: true }))
}

const preview = () => document.querySelector<SVGSVGElement>("svg[role='img']")!
const previewLayer = (layer: string) => preview().querySelector<SVGGElement>(`g[data-layer="${layer}"]`)!
const patternOption = (pattern: string, layer: string) =>
  document
    .querySelector<HTMLInputElement>(`input[name="crest[pattern]"][value="${pattern}"]`)!
    .closest("label")!
    .querySelector<SVGGElement>(`g[data-layer="${layer}"]`)!
const heading = (field: string) =>
  document.querySelector(`[data-crest-editor-target~="choice"][data-field="${field}"]`)!.textContent
const templatePaths = (layer: string, key: string) =>
  Array.from(
    document.querySelector<HTMLTemplateElement>(`template[data-layer="${layer}"][data-key="${key}"]`)!.content
      .firstElementChild?.children ?? [],
  ).map((path) => path.getAttribute("d"))
const paths = (layer: SVGGElement) => Array.from(layer.children).map((path) => path.getAttribute("d"))

const leaveAttempt = () => {
  const visit = new CustomEvent("turbo:before-visit", { cancelable: true, detail: { url: "/fr/squads" } })
  document.dispatchEvent(visit)
  return visit.defaultPrevented
}

describe("the crest editor", () => {
  it("opens on the squad's crest, the icon raised on the tall shield", async () => {
    await mountEditor()

    expect(paths(previewLayer("shape"))).toEqual(templatePaths("shape", "shield"))
    expect(previewLayer("pattern").children).toHaveLength(0)
    expect(previewLayer("icon").getAttribute("transform")).toBe("translate(0 -2)")
    expect(heading("shape")).toBe("Écu")
  })

  it("redraws the preview and the pattern options at once when a shape is chosen", async () => {
    await mountEditor()

    pick("shape", "round")

    expect(paths(previewLayer("shape"))).toEqual(templatePaths("shape", "round"))
    expect(paths(patternOption("stripes", "shape"))).toEqual(templatePaths("shape", "round"))
    expect(paths(patternOption("stripes", "pattern"))).toEqual(templatePaths("pattern", "round-stripes"))
    expect(previewLayer("icon").hasAttribute("transform")).toBe(false)
    expect(heading("shape")).toBe("Rond")
    expect(preview().getAttribute("aria-label")).toBe("Blason : rond, uni, bleu profond et or, étoile, blanc")
  })

  it("draws a chosen pattern on the preview and empties it again for a plain one", async () => {
    await mountEditor()

    pick("pattern", "chevron")
    expect(paths(previewLayer("pattern"))).toEqual(templatePaths("pattern", "shield-chevron"))
    expect(previewLayer("pattern").children.length).toBeGreaterThan(0)

    pick("pattern", "plain")
    expect(previewLayer("pattern").children).toHaveLength(0)
    expect(heading("pattern")).toBe("Uni")
  })

  it("swaps the colour classes of the preview and of every option, and names the colour in its heading", async () => {
    await mountEditor()

    pick("color_1", "violet")
    pick("color_2", "lime")
    pick("icon_color", "gold")

    expect(previewLayer("shape").getAttribute("class")).toBe("crest-swatch--violet")
    expect(previewLayer("pattern").getAttribute("class")).toBe("crest-swatch--lime")
    expect(previewLayer("icon").getAttribute("class")).toBe("crest-swatch--gold")
    const firsts = document.querySelectorAll('[data-crest-editor-target~="swatch"][data-field="color_1"]')
    expect(firsts.length).toBeGreaterThan(6)
    firsts.forEach((layer) => expect(layer.getAttribute("class")).toBe("crest-swatch--violet"))
    expect(heading("color_1")).toBe("Violet")
    expect(heading("color_2")).toBe("Lime")
    expect(heading("icon_color")).toBe("Or")
  })

  it("draws the chosen icon", async () => {
    await mountEditor()

    pick("icon", "eagle")

    expect(paths(previewLayer("icon"))).toEqual(templatePaths("icon", "eagle"))
    expect(heading("icon")).toBe("Aigle")
  })

  it("asks before a visit only once something changed, and lets the form leave when it is saved", async () => {
    await mountEditor()
    document.body.append(serverTemplate(`<dialog id="confirm-dialog"><p data-confirm-message></p></dialog>`).content)
    const dialog = document.querySelector<HTMLDialogElement>("#confirm-dialog")!

    expect(leaveAttempt()).toBe(false)
    expect(dialog.open).toBe(false)

    pick("icon", "crown")
    expect(leaveAttempt()).toBe(true)
    expect(dialog.open).toBe(true)
    expect(dialog.textContent).toBe("Quitter sans enregistrer le blason ?")
    dialog.close("cancel")

    document.querySelector("form")!.dispatchEvent(new Event("submit", { bubbles: true, cancelable: true }))
    expect(leaveAttempt()).toBe(false)
  })

  it("pushes the back stop at once only when the page comes back with an unsaved choice", async () => {
    const pushState = vi.spyOn(history, "pushState")
    await mountEditor()
    expect(pushState).not.toHaveBeenCalled()

    const submitted = editor.replace("&quot;icon&quot;:&quot;star&quot;", "&quot;icon&quot;:&quot;eagle&quot;")
    expect(submitted).not.toBe(editor)
    await mount(submitted, { "crest-editor": CrestEditorController })
    expect(pushState).toHaveBeenCalledTimes(1)
  })
})

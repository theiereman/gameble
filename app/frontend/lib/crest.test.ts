import { describe, expect, it } from "vitest"
import {
  choiceName,
  choosePiece,
  fieldOf,
  hasChanges,
  iconRaise,
  initialState,
  pieceKey,
  previewLabel,
  swatchClass,
  type Choice,
  type CrestNames,
} from "./crest"

const saved: Choice = {
  shape: "shield",
  pattern: "plain",
  color_1: "deep",
  color_2: "gold",
  icon: "star",
  icon_color: "white",
}

const names: CrestNames = {
  shape: { shield: "Écu", round: "Rond", banner: "Bannière" },
  pattern: { plain: "Uni", stripes: "Rayures" },
  color_1: { deep: "Bleu profond", violet: "Violet", gold: "Or" },
  color_2: { deep: "Bleu profond", violet: "Violet", gold: "Or" },
  icon: { star: "Étoile", fleur: "Fleur de lys" },
  icon_color: { white: "Blanc", gold: "Or" },
}

describe("the crest editor's state", () => {
  it("starts on the saved crest with nothing to save, and has changes once a piece differs", () => {
    const state = initialState(saved)
    expect(hasChanges(state)).toBe(false)

    const changed = choosePiece(state, "pattern", "stripes")
    expect(changed.current.pattern).toBe("stripes")
    expect(changed.saved).toBe(saved)
    expect(hasChanges(changed)).toBe(true)
    expect(hasChanges(choosePiece(changed, "pattern", "plain"))).toBe(false)
  })

  it("keeps the same state when the chosen piece is chosen again", () => {
    const state = initialState(saved)
    expect(choosePiece(state, "icon", "star")).toBe(state)
  })

  it("has changes from the start when the page comes back with the submitted choice", () => {
    expect(hasChanges(initialState(saved, { ...saved, icon: "fleur" }))).toBe(true)
  })

  it("reads the field of a picker's radio from its name", () => {
    expect(fieldOf("crest[color_2]")).toBe("color_2")
    expect(fieldOf("crest[size]")).toBeNull()
    expect(fieldOf("authenticity_token")).toBeNull()
  })
})

describe("what the crest editor shows", () => {
  const choice: Choice = {
    shape: "banner",
    pattern: "stripes",
    color_1: "violet",
    color_2: "gold",
    icon: "fleur",
    icon_color: "white",
  }

  it("names the preview by a sentence of the choices", () => {
    expect(
      previewLabel("Blason : %{shape}, %{pattern}, %{color_1} et %{color_2}, %{icon}, %{icon_color}", names, choice),
    ).toBe("Blason : bannière, rayures, violet et or, fleur de lys, blanc")
  })

  it("names each choice for its heading", () => {
    expect(choiceName(names, choice, "color_1")).toBe("Violet")
    expect(choiceName(names, choice, "icon")).toBe("Fleur de lys")
  })

  it("picks the piece each layer clones, a pattern option keeping its own pattern on the chosen shape", () => {
    expect(pieceKey(choice, "shape")).toBe("banner")
    expect(pieceKey(choice, "pattern")).toBe("banner-stripes")
    expect(pieceKey(choice, "pattern", "plain")).toBe("banner-plain")
    expect(pieceKey(choice, "icon")).toBe("fleur")
  })

  it("raises the icon only on a tall shape", () => {
    expect(iconRaise(choice, ["shield", "banner"], "translate(0 -2)")).toBe("translate(0 -2)")
    expect(iconRaise({ ...choice, shape: "round" }, ["shield", "banner"], "translate(0 -2)")).toBeNull()
  })

  it("names the swatch class of a colour", () => {
    expect(swatchClass(choice, "color_2")).toBe("crest-swatch--gold")
  })
})

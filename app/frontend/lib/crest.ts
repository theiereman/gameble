import { t } from "./i18n"

export const CREST_FIELDS = ["shape", "pattern", "color_1", "color_2", "icon", "icon_color"] as const

export type CrestField = (typeof CREST_FIELDS)[number]

export type Choice = Readonly<Record<CrestField, string>>

export type CrestNames = Readonly<Record<CrestField, Readonly<Record<string, string>>>>

export const CREST_LAYERS = ["shape", "pattern", "icon"] as const

export type CrestLayer = (typeof CREST_LAYERS)[number]

export type CrestState = { readonly saved: Choice; readonly current: Choice }

export const NO_CHOICE: Choice = { shape: "", pattern: "", color_1: "", color_2: "", icon: "", icon_color: "" }

export function isCrestField(value: string | undefined): value is CrestField {
  return (CREST_FIELDS as readonly string[]).includes(value ?? "")
}

export function isCrestLayer(value: string | undefined): value is CrestLayer {
  return (CREST_LAYERS as readonly string[]).includes(value ?? "")
}

export function fieldOf(inputName: string): CrestField | null {
  const field = /^crest\[(\w+)\]$/.exec(inputName)?.[1]
  return isCrestField(field) ? field : null
}

export function initialState(saved: Choice, current: Choice = saved): CrestState {
  return { saved, current }
}

export function choosePiece(state: CrestState, field: CrestField, value: string): CrestState {
  if (state.current[field] === value) return state
  return { ...state, current: { ...state.current, [field]: value } }
}

export function hasChanges(state: CrestState): boolean {
  return CREST_FIELDS.some((field) => state.current[field] !== state.saved[field])
}

export function choiceName(names: CrestNames, choice: Choice, field: CrestField): string {
  return names[field][choice[field]] ?? choice[field]
}

export function previewLabel(template: string, names: CrestNames, choice: Choice): string {
  const vars = Object.fromEntries(CREST_FIELDS.map((field) => [field, choiceName(names, choice, field).toLowerCase()]))
  return t(template, vars)
}

export function pieceKey(choice: Choice, layer: CrestLayer, pattern: string = choice.pattern): string {
  if (layer === "shape") return choice.shape
  if (layer === "pattern") return `${choice.shape}-${pattern}`
  return choice.icon
}

export function iconRaise(choice: Choice, tallShapes: readonly string[], raise: string): string | null {
  return tallShapes.includes(choice.shape) ? raise : null
}

export function swatchClass(choice: Choice, field: CrestField): string {
  return `crest-swatch--${choice[field]}`
}

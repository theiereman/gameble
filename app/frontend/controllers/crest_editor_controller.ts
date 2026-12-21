import { Controller } from "@hotwired/stimulus"
import {
  CREST_FIELDS,
  NO_CHOICE,
  choiceName,
  choosePiece,
  fieldOf,
  hasChanges,
  iconRaise,
  initialState,
  isCrestField,
  isCrestLayer,
  pieceKey,
  previewLabel,
  swatchClass,
  type Choice,
  type CrestNames,
  type CrestState,
} from "../lib/crest"
import { writeAttribute, writeText } from "../lib/dom_writes"
import { LeaveGuard } from "../lib/leave_guard"
import { cloneFirstElement } from "../lib/templates"

type CrestStrings = { previewLabel: string; leave: string }

export default class CrestEditorController extends Controller<HTMLElement> {
  static targets = ["layer", "swatch", "choice", "template"]
  static values = { saved: Object, names: Object, strings: Object, tallShapes: Array, iconRaise: String }

  declare readonly layerTargets: SVGGElement[]
  declare readonly swatchTargets: SVGGElement[]
  declare readonly choiceTargets: HTMLElement[]
  declare readonly templateTargets: HTMLTemplateElement[]
  declare readonly savedValue: Choice
  declare readonly namesValue: CrestNames
  declare readonly stringsValue: CrestStrings
  declare readonly tallShapesValue: string[]
  declare readonly iconRaiseValue: string

  private state: CrestState = initialState(NO_CHOICE)
  private templates = new Map<string, HTMLTemplateElement>()
  private readonly guard = new LeaveGuard(
    () => hasChanges(this.state),
    () => this.stringsValue.leave,
  )

  connect(): void {
    this.templates = new Map(
      this.templateTargets.map(
        (template) => [this.templateKey(template.dataset.layer, template.dataset.key), template] as const,
      ),
    )
    this.state = initialState(this.savedValue, this.checkedChoice())
    this.guard.connect()
    if (hasChanges(this.state)) this.guard.changed()
    this.render()
  }

  disconnect(): void {
    this.guard.disconnect()
  }

  choose(event: Event): void {
    const input = event.target
    if (!(input instanceof HTMLInputElement) || input.type !== "radio") return
    const field = fieldOf(input.name)
    if (!field) return
    this.state = choosePiece(this.state, field, input.value)
    this.render()
    this.guard.changed()
  }

  save(): void {
    this.guard.release()
  }

  private checkedChoice(): Choice {
    const entries = CREST_FIELDS.map((field) => {
      const checked = this.element.querySelector<HTMLInputElement>(`input[name="crest[${field}]"]:checked`)
      return [field, checked?.value ?? this.savedValue[field]]
    })
    return Object.fromEntries(entries) as Choice
  }

  private render(): void {
    const choice = this.state.current
    this.layerTargets.forEach((layer) => this.draw(layer, choice))
    this.swatchTargets.forEach((swatch) => {
      const field = swatch.dataset.field
      if (isCrestField(field)) writeAttribute(swatch, "class", swatchClass(choice, field))
    })
    this.choiceTargets.forEach((name) => {
      const field = name.dataset.field
      if (isCrestField(field)) writeText(name, choiceName(this.namesValue, choice, field))
    })
    const preview = this.element.querySelector("svg[role='img']")
    if (preview)
      writeAttribute(preview, "aria-label", previewLabel(this.stringsValue.previewLabel, this.namesValue, choice))
  }

  private draw(layer: SVGGElement, choice: Choice): void {
    const kind = layer.dataset.layer
    if (!isCrestLayer(kind)) return
    if (kind === "icon") this.raiseIcon(layer, choice)
    const key = pieceKey(choice, kind, layer.dataset.pattern)
    if (layer.dataset.key === key) return
    const template = this.templates.get(this.templateKey(kind, key))
    const piece = template ? cloneFirstElement<Element>(template) : null
    layer.replaceChildren(...Array.from(piece?.childNodes ?? []))
    writeAttribute(layer, "data-key", key)
  }

  private raiseIcon(layer: SVGGElement, choice: Choice): void {
    const raise = iconRaise(choice, this.tallShapesValue, this.iconRaiseValue)
    if (raise) writeAttribute(layer, "transform", raise)
    else layer.removeAttribute("transform")
  }

  private templateKey(layer: string | undefined, key: string | undefined): string {
    return `${layer}:${key}`
  }
}

import { Controller } from "@hotwired/stimulus"

const PANEL_ID = "missions"
const LINE = "[data-mission-line]"
const SECTION = "[data-missions-section]"
const FOLD = ".hub-fold"
const HEAD = "[data-missions-head]"

type StreamDetail = { newStream: HTMLElement; render: (stream: HTMLElement) => Promise<void> | void }
type Place = { line: string | undefined; section: string | undefined }

export default class extends Controller<HTMLElement> {
  private pressedOn: Place | null = null
  private focusedOn: Place | null = null
  private unfolded: string[] = []

  pressed(event: Event): void {
    const line = event.target instanceof Element ? event.target.closest<HTMLElement>(`#${PANEL_ID} ${LINE}`) : null
    if (line) this.pressedOn = placeOf(line)
  }

  streamed(event: Event): void {
    const { detail } = event as CustomEvent<StreamDetail>
    if (detail.newStream.getAttribute("target") !== PANEL_ID) return

    const { render } = detail
    const pressed = this.pressedOn
    this.pressedOn = null
    detail.render = async (stream) => {
      const unfolded = unfoldedSections()
      await render(stream)
      unfold(unfolded)
      if (pressed) focusAfter(pressed)
    }
  }

  leaving(): void {
    this.focusedOn = placeOf(document.activeElement)
    this.unfolded = unfoldedSections()
  }

  morphed(): void {
    unfold(this.unfolded)
    if (this.focusedOn && focusIsLost()) headOf(this.focusedOn.section)?.focus()
    this.focusedOn = null
    this.unfolded = []
  }
}

const all = (selector: string): HTMLElement[] =>
  Array.from(document.querySelectorAll<HTMLElement>(`#${PANEL_ID} ${selector}`))

const sectionNameOf = (element: Element | null): string | undefined =>
  element?.closest<HTMLElement>(`#${PANEL_ID} ${SECTION}`)?.dataset.missionsSection

const placeOf = (element: Element | null): Place | null => {
  if (!element?.closest(`#${PANEL_ID}`)) return null
  return { line: element.closest<HTMLElement>(LINE)?.dataset.missionLine, section: sectionNameOf(element) }
}

const sectionNamed = (name: string | undefined): HTMLElement | undefined =>
  all(SECTION).find((section) => section.dataset.missionsSection === name)

const headOf = (name: string | undefined): HTMLElement | null => {
  const section = sectionNamed(name) ?? all(SECTION).at(0)
  return section?.querySelector<HTMLElement>(FOLD) ?? section?.querySelector<HTMLElement>(HEAD) ?? null
}

const unfoldedSections = (): string[] =>
  all(`${FOLD}[aria-expanded="true"]`).flatMap((fold) => sectionNameOf(fold) ?? [])

const focusIsLost = (): boolean => document.activeElement === null || document.activeElement === document.body

function unfold(names: string[]): void {
  for (const name of names) sectionNamed(name)?.querySelector(FOLD)?.setAttribute("aria-expanded", "true")
}

function focusAfter(pressed: Place): void {
  const lines = all(LINE)
  const from = Math.max(
    lines.findIndex((line) => line.dataset.missionLine === pressed.line),
    0,
  )
  const buttons = [...lines.slice(from), ...lines.slice(0, from)].flatMap(
    (line) => line.querySelector<HTMLElement>(".button") ?? [],
  )
  const next = buttons.at(0) ?? headOf(pressed.section)
  next?.focus()
}

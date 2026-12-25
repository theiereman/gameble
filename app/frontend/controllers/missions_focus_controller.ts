import { Controller } from "@hotwired/stimulus"

const PANEL_ID = "missions"
const LINE = "[data-mission-line]"

type StreamDetail = { newStream: HTMLElement; render: (stream: HTMLElement) => Promise<void> | void }

export default class extends Controller<HTMLElement> {
  private pressedLine: string | null = null
  private focusWasInside = false

  pressed(event: Event): void {
    const line = event.target instanceof Element ? event.target.closest<HTMLElement>(`#${PANEL_ID} ${LINE}`) : null
    if (line) this.pressedLine = line.dataset.missionLine ?? null
  }

  streamed(event: Event): void {
    const { detail } = event as CustomEvent<StreamDetail>
    if (this.pressedLine === null || detail.newStream.getAttribute("target") !== PANEL_ID) return

    const { render } = detail
    const pressed = this.pressedLine
    this.pressedLine = null
    detail.render = async (stream) => {
      await render(stream)
      this.focusAfter(pressed)
    }
  }

  leaving(): void {
    this.focusWasInside = panel()?.contains(document.activeElement) ?? false
  }

  morphed(): void {
    if (this.focusWasInside && focusIsLost()) this.head()?.focus()
    this.focusWasInside = false
  }

  private focusAfter(pressed: string): void {
    const lines = Array.from(panel()?.querySelectorAll<HTMLElement>(LINE) ?? [])
    const from = Math.max(
      lines.findIndex((line) => line.dataset.missionLine === pressed),
      0,
    )
    const buttons = [...lines.slice(from), ...lines.slice(0, from)].flatMap(
      (line) => line.querySelector<HTMLElement>(".button") ?? [],
    )
    const next = buttons.at(0) ?? this.head()
    next?.focus()
  }

  private head(): HTMLElement | null {
    const root = panel()
    return (
      root?.querySelector<HTMLElement>(".hub-fold") ?? root?.querySelector<HTMLElement>("[data-missions-head]") ?? null
    )
  }
}

const panel = (): HTMLElement | null => document.getElementById(PANEL_ID)

const focusIsLost = (): boolean => document.activeElement === null || document.activeElement === document.body

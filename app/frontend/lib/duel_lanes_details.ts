import { focusCard } from "./duel_lanes_focus"
import { cloneContent } from "./templates"

export type CardSheet = {
  element: HTMLElement
  bodyTarget: HTMLElement
  open(opener: HTMLElement): void
  close(): void
}

type Board = {
  root: HTMLElement
  templates: () => HTMLTemplateElement[]
  shown: () => HTMLElement[]
}

// The sheet stands outside the board, so it outlives a pushed board and has to be brought back in line with it.
export class CardDetails {
  private readonly closed = (): void => {
    const key = this.sheet.element.dataset.cardKey
    delete this.sheet.element.dataset.cardKey
    if (key && this.focusLost()) this.focus(key)
  }

  constructor(
    private readonly sheet: CardSheet,
    private readonly board: Board,
  ) {
    sheet.element.addEventListener("close", this.closed)
  }

  release(): void {
    this.sheet.element.removeEventListener("close", this.closed)
  }

  show(opener: HTMLElement): void {
    const key = opener.dataset.cardKey!
    if (!this.fill(key)) return
    this.sheet.element.dataset.cardKey = key
    this.sheet.open(opener)
  }

  // Closes the sheet when its card is no longer on the board; its figures wait for the end of a staged reveal.
  sync(): void {
    const key = this.sheet.element.dataset.cardKey
    if (!key || !this.sheet.element.hasAttribute("open")) return
    if (!this.template(key)) {
      this.sheet.close()
      return this.focus(key)
    }
    if (!this.board.root.hasAttribute("data-staging")) this.fill(key)
  }

  private focusLost(): boolean {
    const active = document.activeElement
    return !active || active === document.body || this.sheet.element.contains(active)
  }

  private fill(key: string): boolean {
    const template = this.template(key)
    if (template) this.sheet.bodyTarget.replaceChildren(cloneContent(template))
    return template !== undefined
  }

  private template(key: string): HTMLTemplateElement | undefined {
    return this.board.templates().find((template) => template.dataset.key === key)
  }

  private focus(key: string): void {
    focusCard(this.board.root, key, this.board.shown())
  }
}

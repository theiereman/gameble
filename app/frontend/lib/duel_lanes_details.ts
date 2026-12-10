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
    const [first] = this.shownKeys()
    delete this.sheet.element.dataset.cardKey
    if (first && this.focusLost()) this.focus(first)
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

  show(opener: HTMLElement, cards: HTMLElement[] = [opener]): void {
    const keys = cards.map((card) => card.dataset.cardKey!)
    if (!this.fill(keys)) return
    this.sheet.element.dataset.cardKey = keys.join(" ")
    this.sheet.open(opener)
  }

  // Closes the sheet when its card is no longer on the board; its figures wait for the end of a staged reveal.
  sync(): void {
    const keys = this.shownKeys()
    if (keys.length === 0 || !this.sheet.element.hasAttribute("open")) return
    if (keys.some((key) => !this.template(key))) {
      this.sheet.close()
      return this.focus(keys[0])
    }
    if (!this.board.root.hasAttribute("data-staging")) this.fill(keys)
  }

  private shownKeys(): string[] {
    return this.sheet.element.dataset.cardKey?.split(" ") ?? []
  }

  private focusLost(): boolean {
    const active = document.activeElement
    return !active || active === document.body || this.sheet.element.contains(active)
  }

  private fill(keys: string[]): boolean {
    const templates = keys.map((key) => this.template(key)).filter((template) => template !== undefined)
    if (templates.length < keys.length) return false
    this.sheet.element.querySelector(".modal__title")!.textContent = templates[0].dataset.title!
    this.sheet.bodyTarget.replaceChildren(...templates.map((template) => cloneContent(template)))
    return true
  }

  private template(key: string): HTMLTemplateElement | undefined {
    return this.board.templates().find((template) => template.dataset.key === key)
  }

  private focus(key: string): void {
    focusCard(this.board.root, key, this.board.shown())
  }
}

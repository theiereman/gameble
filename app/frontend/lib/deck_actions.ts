// Where the actions of the chosen card hang: one host at a time, filled from a server-rendered template.
export class DeckActions {
  private current: HTMLElement | null = null

  get host(): HTMLElement | null {
    return this.current
  }

  // A null template marks the host as chosen without offering it any action.
  show(host: HTMLElement | null, template: HTMLTemplateElement | null, kind: "place" | "entry"): void {
    const offered = host && template ? kind : ""
    if (host === this.current && (!host || (host.dataset.actions ?? "") === offered)) return
    this.clear()
    if (host) {
      host.dataset.selected = ""
      if (template) {
        host.append(template.content.cloneNode(true))
        host.dataset.actions = kind
      }
    }
    this.current = host
  }

  private clear(): void {
    if (!this.current) return
    this.current.querySelector(".deck-actions")?.remove()
    delete this.current.dataset.selected
    delete this.current.dataset.actions
  }
}

import { Controller } from "@hotwired/stimulus"
import { dispatchGameble } from "../lib/events"
import { columnsOf, nextIndex } from "../lib/grid_keys"
import { sendChoice, tileKey } from "../lib/menu_theme_picker"

export default class extends Controller<HTMLElement> {
  static targets = ["tile", "option", "note", "status", "failure"]
  static values = { active: String }

  declare readonly tileTargets: HTMLElement[]
  declare readonly optionTargets: HTMLElement[]
  declare readonly noteTargets: HTMLElement[]
  declare readonly statusTarget: HTMLElement
  declare readonly failureTarget: HTMLTemplateElement
  declare activeValue: string

  private saving = false

  move(event: KeyboardEvent): void {
    if (event.defaultPrevented || event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
    const options = this.optionTargets
    const index = options.findIndex((option) => option.contains(event.target as Node))
    if (index === -1) return
    const columns = columnsOf(options.map((option) => option.getBoundingClientRect().top))
    const next = nextIndex(event.key, index, options.length, columns)
    if (next === null) return
    event.preventDefault()
    options[next]?.focus()
  }

  explain(event: Event): void {
    const tile = this.tileOf(event.currentTarget)
    if (tile) this.showNote(tile)
  }

  async choose(event: SubmitEvent): Promise<void> {
    const form = event.target as HTMLFormElement
    const tile = this.tileOf(form)
    if (!tile) return
    event.preventDefault()
    if (this.saving || tile.dataset.key === this.activeValue) return

    this.saving = true
    const theme = String(new FormData(form).get("theme") ?? "")
    const result = await sendChoice({ url: form.action, theme, csrfToken: this.csrfToken() })
    this.saving = false
    const chosen = result.kind === "chosen" ? this.tileFor(tileKey(result.theme)) : undefined
    if (result.kind === "chosen" && chosen) {
      this.check(chosen)
      dispatchGameble("gameble:menu-theme-chosen", { theme: result.theme })
      this.dispatch("chosen", { detail: { theme: result.theme, name: chosen.dataset.name } })
      this.announce(result.announcement)
    } else {
      this.showNote(tile, result.kind === "refused" ? result.message : this.failureTarget.content.textContent?.trim())
    }
  }

  private check(chosen: HTMLElement): void {
    this.activeValue = chosen.dataset.key ?? ""
    this.optionTargets.forEach((option) => option.setAttribute("aria-checked", String(chosen.contains(option))))
    this.hideNotes()
  }

  private showNote(tile: HTMLElement, message?: string): void {
    this.hideNotes()
    const note = this.noteTargets.find((candidate) => tile.contains(candidate))
    if (!note) return
    if (message) note.textContent = message
    note.hidden = false
    this.announce(note.textContent?.trim() ?? "")
  }

  private hideNotes(): void {
    this.noteTargets.forEach((note) => (note.hidden = true))
  }

  private announce(message: string): void {
    this.statusTarget.textContent = ""
    window.requestAnimationFrame(() => (this.statusTarget.textContent = message))
  }

  private tileOf(target: EventTarget | null): HTMLElement | null {
    if (!(target instanceof Element)) return null
    const tile = target.closest<HTMLElement>("[data-menu-theme-picker-target~='tile']")
    return tile && this.element.contains(tile) ? tile : null
  }

  private tileFor(key: string): HTMLElement | undefined {
    return this.tileTargets.find((tile) => tile.dataset.key === key)
  }

  private csrfToken(): string | null {
    return document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content ?? null
  }
}

type Figures = { attack: number; defence: number; full: number }
type Stand = Figures & { base: number; shifts: (Figures & { cause: number })[]; end: Figures | null }

const STANDING = ".arena-slot[data-stand]"

// The attack and defence every card on the board shows while a turn plays: the server sends what each stood at when the
// playback starts, how each power shifts it and where it ends; the hits in between come off as they land.
export class CardFigures {
  private readonly shown = new Map<HTMLElement, { stand: Stand; now: Figures }>()

  constructor(root: HTMLElement) {
    for (const slot of root.querySelectorAll<HTMLElement>(STANDING)) {
      const stand = JSON.parse(slot.dataset.stand!) as Stand
      this.show(slot, stand, stand)
    }
  }

  shift(cause: number): void {
    this.shown.forEach(({ stand, now }, slot) => {
      const shift = stand.shifts.find((one) => one.cause === cause)
      if (!shift) return
      this.show(slot, stand, {
        attack: now.attack + shift.attack,
        defence: now.defence + shift.defence,
        full: now.full + shift.full,
      })
    })
  }

  hit(slot: HTMLElement, amount: number): void {
    const known = this.shown.get(slot)
    if (known) this.show(slot, known.stand, { ...known.now, defence: known.now.defence - amount })
  }

  heal(slot: HTMLElement): void {
    const known = this.shown.get(slot)
    if (known) this.show(slot, known.stand, { ...known.now, defence: known.now.full })
  }

  endAll(): void {
    this.shown.forEach((_, slot) => this.end(slot))
  }

  private end(slot: HTMLElement): void {
    const stand = this.shown.get(slot)?.stand
    if (stand?.end) this.show(slot, stand, stand.end)
  }

  private show(slot: HTMLElement, stand: Stand, { attack, defence, full }: Figures): void {
    this.shown.set(slot, { stand, now: { attack, defence, full } })
    const left = Math.max(defence, 0)
    for (const card of slot.querySelectorAll(".arena-card")) {
      card.classList.toggle("arena-card--worn", left < full)
      card.classList.toggle("arena-card--boosted", attack > stand.base)
      this.write(card, ".arena-card__stat--attack", String(attack))
      this.write(card, ".arena-card__left", String(left))
      this.write(card, ".arena-card__full", `/${full}`)
      card.querySelector(".arena-card__full")?.toggleAttribute("hidden", left >= full)
    }
  }

  private write(card: Element, selector: string, text: string): void {
    const place = card.querySelector(selector)
    if (place) place.textContent = text
  }
}

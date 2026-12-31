import { affordable, cardOn, slotOf, type Plan } from "./duel_arena"

export function paintHand(cards: HTMLElement[], plan: Plan, selected: HTMLElement | null, open: boolean): void {
  for (const card of cards) {
    const index = Number(card.dataset.index)
    const placed = slotOf(plan, index) !== undefined
    card.setAttribute("aria-pressed", String(card === selected))
    card.classList.toggle("arena-hand__card--placed", placed)
    const payable = affordable(plan, Number(card.dataset.cost), index)
    card.classList.toggle("arena-hand__card--dear", !placed && !payable)
    card.classList.toggle("arena-hand__card--playable", open && !placed && payable)
  }
}

export function paintSlots(slots: HTMLElement[], plan: Plan, aiming: boolean): void {
  for (const slot of slots) {
    const taken = cardOn(plan, Number(slot.dataset.slot)) !== undefined
    slot.classList.toggle("arena-slot--planned", taken)
    slot.classList.toggle("arena-slot--aimed", aiming && slot.dataset.open === "true" && !taken)
    const drop = slot.querySelector<HTMLButtonElement>(":scope > .arena-slot__drop")
    if (drop) drop.hidden = taken
  }
}

export function paintPips(pips: HTMLElement[], left: number, energy: number): void {
  pips.forEach((pip, at) => {
    pip.classList.toggle("arena-energy__pip--left", at < left)
    pip.classList.toggle("arena-energy__pip--spent", at >= left && at < energy)
  })
}

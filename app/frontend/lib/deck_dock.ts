import { addRefusal, costOf, type Card, type Formation } from "./deck_editor"
import { writeFlag, writeHidden, writeText, writeWrappedButton } from "./dom_writes"
import { t } from "./i18n"

type Strings = Record<string, string>

// The card the player chose: a place of the line-up by its number from 0, or a card of the collection.
export type Chosen = { place: number } | { card: Card } | null

export function dockLine(formation: Formation, chosen: Chosen, budget: number, strings: Strings): string {
  if (!chosen) return ""
  if ("place" in chosen) {
    const card = formation[chosen.place]?.title ?? ""
    return t(strings.placeFilled ?? "", { card, position: chosen.place + 1 })
  }
  const { title, cost } = chosen.card
  return t(strings.dockCard ?? "", { card: title, cost, outcome: outcome(formation, chosen.card, budget, strings) })
}

function outcome(formation: Formation, card: Card, budget: number, strings: Strings): string {
  const refusal = addRefusal(formation, card)
  if (refusal) return (refusal === "full" ? strings.full : strings.gameInDeck) ?? ""
  const over = costOf(formation) + card.cost - budget
  if (over > 0) return t(strings.tooExpensiveBy ?? "", { over })
  return t(strings.dockPosition ?? "", { position: formation.length + 1 })
}

export function writeMoves(host: Element, formation: Formation, place: number, strings: Strings): void {
  const card = formation[place]?.title ?? ""
  const advance = host.querySelector<HTMLElement>('[data-deck-move="advance"]')
  const retreat = host.querySelector<HTMLElement>('[data-deck-move="retreat"]')
  if (advance) writeWrappedButton(advance, place === 0, t(strings.advanceNamed ?? "", { card }))
  if (retreat) writeWrappedButton(retreat, place === formation.length - 1, t(strings.retreatNamed ?? "", { card }))
}

export function writeDock(
  dock: HTMLElement,
  formation: Formation,
  chosen: Chosen,
  budget: number,
  strings: Strings,
): void {
  writeHidden(dock, chosen === null)
  if (!chosen) return
  writeText(dock.querySelector("[data-dock-line]"), dockLine(formation, chosen, budget, strings))
  const kind = "place" in chosen ? "place" : "entry"
  for (const part of dock.querySelectorAll<HTMLElement>("[data-dock]")) writeHidden(part, part.dataset.dock !== kind)
  if ("place" in chosen) return writeMoves(dock, formation, chosen.place, strings)
  const add = dock.querySelector("[data-dock-add] button")
  if (add) writeFlag(add, "aria-disabled", addRefusal(formation, chosen.card) !== null)
}

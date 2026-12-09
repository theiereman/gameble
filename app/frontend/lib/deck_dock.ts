import { costAfter, mayRemove, refusal, type Card, type Formation, type Rules } from "./deck_editor"
import { writeFlag, writeHidden, writeText } from "./dom_writes"
import { t } from "./i18n"

type Strings = Record<string, string>

// The card the player chose: a place of the deck by its number from 0, or a card of the collection.
export type Chosen = { place: number } | { card: Card } | null

export function refusalWords(code: ReturnType<typeof refusal>, strings: Strings): string {
  if (code === "too_expensive") return strings.tooExpensive ?? ""
  if (code === "game_in_deck") return strings.gameInDeck ?? ""
  return code === "full" ? (strings.full ?? "") : ""
}

export function dockLine(formation: Formation, chosen: Chosen, rules: Rules, strings: Strings): string {
  if (!chosen) return ""
  if ("place" in chosen) {
    const card = formation[chosen.place]
    return t(strings.placeFilled ?? "", { card: card?.title ?? "", cost: card?.cost ?? 0 })
  }
  const code = refusal(formation, chosen.card, rules)
  const outcome = code
    ? refusalWords(code, strings)
    : t(strings.dockTotal ?? "", { total: costAfter(formation, chosen.card, null), budget: rules.budget })
  return t(strings.dockCard ?? "", { card: chosen.card.title, cost: chosen.card.cost, outcome })
}

export function writeDock(
  dock: HTMLElement,
  formation: Formation,
  chosen: Chosen,
  rules: Rules,
  strings: Strings,
): void {
  writeHidden(dock, chosen === null)
  if (!chosen) return
  writeText(dock.querySelector("[data-dock-line]"), dockLine(formation, chosen, rules, strings))
  const kind = "place" in chosen ? "place" : "entry"
  for (const part of dock.querySelectorAll<HTMLElement>("[data-dock]")) writeHidden(part, part.dataset.dock !== kind)
  writeHidden(dock.querySelector("[data-dock-remove]"), !mayRemove(formation, rules))
  const add = dock.querySelector("[data-dock-add] button")
  if (add && "card" in chosen) writeFlag(add, "aria-disabled", refusal(formation, chosen.card, rules) !== null)
}

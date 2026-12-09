import { refusalWords } from "./deck_dock"
import { costAfter, refusal, type Card, type Formation, type Rules } from "./deck_editor"
import { t } from "./i18n"

type Strings = Record<string, string>

// A collection card's name: what taking the place of the chosen deck card would cost the deck, or what it costs alone.
export function entryName(
  strings: Strings,
  card: Card,
  season: string,
  formation: Formation,
  rules: Rules,
  replacing: number | null,
): string {
  const template = replacing === null ? strings.entry : strings.replaceNamed
  return t(template ?? "", {
    card: card.title,
    old: formation[replacing ?? 0]?.title ?? "",
    season,
    cost: card.cost,
    total: costAfter(formation, card, replacing),
    budget: rules.budget,
  })
}

// What the offered card would do from a place: the cost the deck would have, or the reason it cannot.
export function outcomeWords(
  strings: Strings,
  formation: Formation,
  rules: Rules,
  card: Card,
  replacing: number | null,
): string {
  const code = refusal(formation, card, rules, replacing)
  return code
    ? refusalWords(code, strings)
    : t(strings.costAfter ?? "", { total: costAfter(formation, card, replacing) })
}

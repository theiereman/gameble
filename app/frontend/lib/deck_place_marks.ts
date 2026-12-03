import { costAfter, refusalFor, type Card, type Places } from "./deck_editor"
import { writeHidden, writeText } from "./dom_writes"
import { t } from "./i18n"

// While a collection card is dragged, each place says what dropping it there would cost, or why it cannot.
export function markLanding(
  placeTargets: HTMLElement[],
  places: Places,
  card: Card,
  budget: number,
  strings: Record<string, string>,
): void {
  placeTargets.forEach((place, index) => {
    const reason = refusalFor(places, index, card, budget)
    place.dataset.preview = reason ?? "fits"
    const after = place.querySelector<HTMLElement>(".deck-place__after")
    writeText(
      after,
      reason
        ? (strings[reason === "game_in_deck" ? "gameInDeck" : "tooExpensive"] ?? "")
        : t(strings.cost ?? "", { cost: costAfter(places, index, card) }),
    )
    writeHidden(after, false)
  })
}

export function clearMarks(placeTargets: HTMLElement[]): void {
  for (const place of placeTargets) {
    delete place.dataset.dragging
    delete place.dataset.drop
    delete place.dataset.preview
    writeHidden(place.querySelector(".deck-place__after"), true)
  }
}

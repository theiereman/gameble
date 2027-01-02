import { SHATTERED } from "./duel_arena_defeat"
import { boxOf } from "./duel_arena_turned"
import { CONQUERED } from "./duel_arena_victory"

export const DRAWN = "arena-hand__card--drawn"
export const DEALT = "arena-hand__card--dealt"
const ARRIVALS = [DRAWN, DEALT]
const PLAYBACK_MARKS = ["arena-slot--unlocked", ...ARRIVALS]

// A card's arrival plays once: left on, it would play again whenever the card moves to a slot.
export function playOnce(card: HTMLElement, arrival: string): void {
  leaveFromPile(card)
  card.classList.add(arrival)
  const played = (event: AnimationEvent) => {
    if (event.target !== card) return
    card.classList.remove(arrival)
    card.removeEventListener("animationend", played)
  }
  card.addEventListener("animationend", played)
}

// A card drawn or dealt sets off from the player's own pile.
function leaveFromPile(card: HTMLElement): void {
  const summary = card.closest(".arena")?.querySelector(".arena-pile--mine .arena-pile__summary")
  if (!summary) return
  const pile = boxOf(summary)
  const at = boxOf(card)
  card.style.setProperty("--from-x", `${pile.left + pile.width / 2 - (at.left + at.width / 2)}px`)
  card.style.setProperty("--from-y", `${pile.top + pile.height / 2 - (at.top + at.height / 2)}px`)
}

function placeOf(element: HTMLElement): string {
  const { index, side, slot } = element.dataset
  return index ? `.arena-hand__card[data-index="${index}"]` : `.arena-slot[data-side="${side}"][data-slot="${slot}"]`
}

// The marks a playback leaves (slots it unlocked, cards it drew or dealt) outlive a morph of the same turn, and an
// arrival still moving carries on from where it was.
export function keepPlaybackMarks(root: HTMLElement): () => void {
  const kept = PLAYBACK_MARKS.flatMap((mark) =>
    [...root.querySelectorAll<HTMLElement>(`.${mark}`)].map((element) => ({
      mark,
      at: placeOf(element),
      played: element.getAnimations?.()[0]?.currentTime ?? null,
    })),
  )
  const over = [SHATTERED, CONQUERED].filter((ending) => root.classList.contains(ending))
  return () => {
    root.classList.add(...over)
    kept.forEach(({ mark, at, played }) => {
      const element = root.querySelector<HTMLElement>(at)
      if (!element || !ARRIVALS.includes(mark)) return element?.classList.add(mark)
      playOnce(element, mark)
      if (played !== null) element.getAnimations?.().forEach((animation) => (animation.currentTime = played))
    })
  }
}

// The status regions stand outside the board, which a push replaces whole: only a region already on the page is read.
export function announce(replay: HTMLTemplateElement): void {
  const { sentence, warning, turn } = replay.dataset
  say("lanes-announcement", sentence)
  const last = !replay.nextElementSibling?.matches(
    `[data-duel-lanes-target~="replay"][data-turn="${Number(turn) + 1}"]`,
  )
  say("lanes-warning-announcement", last ? warning : undefined)
}

function say(id: string, sentence: string | undefined): void {
  const region = document.getElementById(id)
  if (region) region.textContent = sentence ?? ""
}

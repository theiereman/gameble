// Imported before Turbo, so its popstate listener runs before Turbo's own: a page can hold Back before Turbo restores.
type Hold = (event: PopStateEvent) => boolean

let hold: Hold | null = null

window.addEventListener("popstate", (event) => {
  if (hold?.(event)) event.stopImmediatePropagation()
})

export function holdBack(next: Hold): void {
  hold = next
}

export function releaseBack(current: Hold): void {
  if (hold === current) hold = null
}

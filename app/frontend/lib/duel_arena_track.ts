export type LeadState = { lead: number; goal: number }

const STEP = /^arena-track--(ahead|behind|tens-\d+|units-\d+)$/

const trackIn = (root: HTMLElement) => root.querySelector<HTMLElement>(".arena-track")

export function leadState(root: HTMLElement): LeadState | undefined {
  const track = trackIn(root)
  const goal = Number(track?.getAttribute("aria-valuemax"))
  return track && goal ? { lead: Number(track.dataset.lead), goal } : undefined
}

export function drawLead(root: HTMLElement, { lead, goal }: LeadState): void {
  const track = trackIn(root)
  const figure = track?.querySelector(".arena-track__lead")
  if (!track || !figure) return
  const hundredths = Math.min(Math.floor((Math.abs(lead) * 100) / goal), 100)
  track.classList.remove(...[...track.classList].filter((name) => STEP.test(name)))
  track.classList.add(`arena-track--tens-${Math.floor(hundredths / 10)}`, `arena-track--units-${hundredths % 10}`)
  if (lead) track.classList.add(lead > 0 ? "arena-track--ahead" : "arena-track--behind")
  track.dataset.shown = String(lead)
  figure.textContent = lead ? String(Math.abs(lead)) : ""
}

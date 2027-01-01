// goal: the lead that wins now; full: the lead that won when the duel began, the whole length of the bar.
export type LeadState = { lead: number; goal: number; full: number }

const STEP = /^arena-track--(ahead|behind|full|(tens|units|goal)-\d+)$/

const trackIn = (root: HTMLElement) => root.querySelector<HTMLElement>(".arena-track")

export function leadState(root: HTMLElement): LeadState | undefined {
  const track = trackIn(root)
  const goal = Number(track?.getAttribute("aria-valuemax"))
  return track && goal ? { lead: Number(track.dataset.lead), goal, full: Number(track.dataset.full) } : undefined
}

export function drawLead(root: HTMLElement, { lead, goal, full }: LeadState): void {
  const track = trackIn(root)
  const figure = track?.querySelector(".arena-track__lead")
  if (!track || !figure) return
  const hundredths = Math.floor((Math.min(Math.abs(lead), goal) * 100) / full)
  track.classList.remove(...[...track.classList].filter((name) => STEP.test(name)))
  track.classList.add(`arena-track--tens-${Math.floor(hundredths / 10)}`, `arena-track--units-${hundredths % 10}`)
  if (lead) track.classList.add(lead > 0 ? "arena-track--ahead" : "arena-track--behind")
  if (goal < full) track.classList.add(`arena-track--goal-${Math.floor((goal * 10) / full)}`)
  if (Math.abs(lead) >= goal) track.classList.add("arena-track--full")
  track.dataset.shown = String(lead)
  track.dataset.goal = String(goal)
  figure.textContent = lead ? String(Math.abs(lead)) : ""
}

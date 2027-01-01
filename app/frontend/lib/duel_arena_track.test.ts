// @vitest-environment happy-dom
import { expect, it } from "vitest"
import { serverTemplate } from "./server_html"
import { drawLead } from "./duel_arena_track"

it("fills the bar by hundredths of the goal, up to where it ends now, leaving no trace of where it was", () => {
  document.body.replaceChildren(
    serverTemplate(
      '<div class="arena-track arena-track--tens-2 arena-track--units-5 arena-track--ahead"><span class="arena-track__lead">25</span></div>',
    ).content,
  )
  const track = document.querySelector(".arena-track")!
  const figure = track.querySelector(".arena-track__lead")!

  drawLead(document.body, { lead: -108, goal: 100, full: 100 })
  expect([...track.classList].sort()).toEqual([
    "arena-track",
    "arena-track--behind",
    "arena-track--full",
    "arena-track--tens-10",
    "arena-track--units-0",
  ])
  expect(figure.textContent).toBe("108")

  drawLead(document.body, { lead: 0, goal: 100, full: 100 })
  expect(track.className).not.toMatch(/ahead|behind/)
  expect(figure.textContent).toBe("")

  drawLead(document.body, { lead: 75, goal: 70, full: 100 })
  expect([...track.classList].sort()).toEqual([
    "arena-track",
    "arena-track--ahead",
    "arena-track--full",
    "arena-track--goal-7",
    "arena-track--tens-7",
    "arena-track--units-0",
  ])
})

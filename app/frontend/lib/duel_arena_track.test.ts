// @vitest-environment happy-dom
import { expect, it } from "vitest"
import { serverTemplate } from "./server_html"
import { rollCart } from "./duel_arena_track"

it("moves the cart by hundredths of the goal, leaving no trace of where it was", () => {
  document.body.replaceChildren(
    serverTemplate(
      '<div class="arena-track arena-track--tens-2 arena-track--units-5 arena-track--ahead arena-track--shoved"><span class="arena-track__lead">25</span></div>',
    ).content,
  )
  const track = document.querySelector(".arena-track")!
  const figure = track.querySelector(".arena-track__lead")!

  rollCart(document.body, { lead: -108, goal: 100 })
  expect([...track.classList].sort()).toEqual([
    "arena-track",
    "arena-track--behind",
    "arena-track--shoved",
    "arena-track--tens-10",
    "arena-track--units-0",
  ])
  expect(figure.textContent).toBe("108")

  rollCart(document.body, { lead: 0, goal: 100 })
  expect(track.className).not.toMatch(/ahead|behind/)
  expect(figure.textContent).toBe("")
})

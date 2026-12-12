import { expect, vi } from "vitest"
import pageHtml from "../../../test/frontend_fixtures/booster_page.html?raw"
import { fakeFetch, type FakeRoutes } from "./fake_fetch"
import { useFakeTimers } from "./fake_timers"
import { fakeTurbo } from "./fake_turbo"
import { mount } from "./mount"

export const card = (position: number) => `.booster-card:nth-child(${position})`

export async function settle(ms = 8000) {
  await vi.advanceTimersByTimeAsync(ms)
}

export const jsonRefusal = (code: string, message: string) => ({
  status: 422,
  headers: { "Content-Type": "application/json" },
  body: JSON.stringify({ error: { code, message } }),
})

// Mounts the booster page on a fake clock with motion reduced, the opening exchange answering as `routes` say.
export async function mountBooster(routes: FakeRoutes = {}, html: string = pageHtml) {
  useFakeTimers()
  document.documentElement.dataset.motion = "reduced"
  const fetched = fakeFetch({ "POST /en/packs/TOKEN/reveal": {}, ...routes })
  const turbo = fakeTurbo()
  await mount(html, "all")
  return { ...fetched, turbo }
}

export function activateCanister() {
  document.querySelector<HTMLButtonElement>(".booster-canister")?.click()
}

// Mounts the page with its held capsule and deals the hand.
export async function openBooster(routes: FakeRoutes = {}, html: string = pageHtml) {
  const mounted = await mountBooster({ "POST /en/packs": { status: 204 }, ...routes }, html)
  activateCanister()
  await settle()
  expect(document.querySelectorAll(".booster-card[data-dealt]")).toHaveLength(5)
  expect(document.querySelector("#booster")?.getAttribute("data-status")).toBe("inventory")
  return mounted
}

export async function reveal(position: number) {
  document.querySelector<HTMLElement>(`${card(position)} .booster-card__hit`)?.click()
  await settle()
  expect(document.querySelector(`${card(position)}[data-revealed]`)).not.toBeNull()
}

// A narrow window: the width queries match, so the screen lays out as on a phone. Call before mounting.
export function onPhone() {
  const wide = window.matchMedia
  window.matchMedia = (query: string) => {
    const list = wide(query)
    return /max-width/.test(query) ? Object.defineProperty(list, "matches", { value: true }) : list
  }
}

export function cleanBoosterScreen() {
  delete document.documentElement.dataset.motion
}

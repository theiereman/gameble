import { afterEach, beforeEach, vi } from "vitest"
import { stopMounted } from "./mount"
import { installPolyfills } from "./polyfills"

beforeEach(() => {
  installPolyfills()
})

afterEach(() => {
  stopMounted()
  document.body.replaceChildren()
  document.head.querySelector('meta[name="csrf-token"]')?.remove()
  vi.useRealTimers()
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
  window.localStorage.clear()
  window.sessionStorage.clear()
})

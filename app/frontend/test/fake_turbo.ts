import { vi } from "vitest"

export function fakeTurbo() {
  const turbo = {
    visit: vi.fn(),
    cache: { clear: vi.fn() },
    session: { drive: true },
    renderStreamMessage: vi.fn(),
    config: { forms: { confirm: vi.fn(async () => true) } },
  }
  Object.defineProperty(window, "Turbo", { configurable: true, writable: true, value: turbo })
  return turbo
}

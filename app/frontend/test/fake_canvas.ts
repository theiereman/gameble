import { vi } from "vitest"

// happy-dom has no 2D context: this one only counts the squares filled.
export function fakeCanvas() {
  const context = { clearRect: vi.fn(), fillRect: vi.fn(), setTransform: vi.fn(), fillStyle: "", globalAlpha: 1 }
  vi.spyOn(HTMLCanvasElement.prototype, "getContext").mockReturnValue(context as unknown as CanvasRenderingContext2D)
  return context
}

import { Controller } from "@hotwired/stimulus"
import { describe, expect, it, vi } from "vitest"
import { fakeFetch } from "./fake_fetch"
import { useFakeTimers } from "./fake_timers"
import { fakeTurbo } from "./fake_turbo"
import { mount } from "./mount"
import { intersect } from "./polyfills"

class GreetController extends Controller {
  static targets = ["name"]
  declare readonly nameTarget: HTMLElement

  connect() {
    this.nameTarget.textContent = "ready"
  }
}

describe("the dom test helpers", () => {
  it("mounts server markup under the named controllers", async () => {
    await mount(`<div data-controller="greet"><span data-greet-target="name"></span></div>`, { greet: GreetController })

    expect(document.querySelector("span")?.textContent).toBe("ready")
  })

  it("registers every controller of the application with all", async () => {
    const application = await mount("<div></div>", "all")

    expect(application.router.modules.length).toBeGreaterThan(50)
  })

  it("answers fetch from its routes and sends the csrf meta tag along", async () => {
    const { calls } = fakeFetch({ "POST /ping": { body: "pong" } })

    const response = await fetch("/ping", { method: "POST" })

    expect(await response.text()).toBe("pong")
    expect(calls).toHaveLength(1)
    expect(document.querySelector('meta[name="csrf-token"]')).not.toBeNull()
    await expect(fetch("/missing")).rejects.toThrow("no route")
  })

  it("fakes Turbo and the clock", () => {
    const turbo = fakeTurbo()
    useFakeTimers()
    const tick = vi.fn()
    setTimeout(tick, 1000)

    vi.advanceTimersByTime(1000)
    window.Turbo.visit("/somewhere")

    expect(tick).toHaveBeenCalledOnce()
    expect(turbo.visit).toHaveBeenCalledWith("/somewhere")
  })

  it("fires an intersection observer by hand", () => {
    const seen = vi.fn()
    const target = document.createElement("div")
    new IntersectionObserver(seen).observe(target)

    intersect(target, true)

    expect(seen).toHaveBeenCalledOnce()
  })

  it("leaves nothing behind between tests", () => {
    expect(document.body.children).toHaveLength(0)
    expect(window.localStorage.length).toBe(0)
  })
})

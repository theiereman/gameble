import { describe, expect, it } from "vitest"
import tile from "../../../test/frontend_fixtures/market_health_alert.html?raw"
import { mount } from "../test/mount"
import AlertIgnoreController from "./alert_ignore_controller"

const root = () => document.querySelector<HTMLElement>("[data-health-indicator]")!
const alert = () => document.querySelector<HTMLElement>("[data-health-alert]")!
const mountTile = (html = tile) => mount(html, { "alert-ignore": AlertIgnoreController })

const ignore = () => document.querySelector<HTMLButtonElement>('[data-action="alert-ignore#ignore"]')!.click()

describe("ignoring a market health alert", () => {
  it("hides it, and keeps it hidden when the page comes back with the same value", async () => {
    await mountTile()

    ignore()
    expect(alert().hidden).toBe(true)
    expect(root().classList.contains("market-health__tile--alert")).toBe(false)

    await mountTile()
    expect(alert().hidden).toBe(true)
  })

  it("shows it again once the indicator's value changes", async () => {
    await mountTile()
    ignore()

    await mountTile(tile.replace('data-alert-ignore-value-value="3400"', 'data-alert-ignore-value-value="3500"'))

    expect(alert().hidden).toBe(false)
    expect(root().classList.contains("market-health__tile--alert")).toBe(true)
  })
})

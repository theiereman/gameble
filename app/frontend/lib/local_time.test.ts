// @vitest-environment happy-dom
import { describe, expect, it } from "vitest"
import { formatLocalTime, isLocalTimeStyle, type LocalTimePatterns, pagePatterns } from "./local_time"

const french: LocalTimePatterns = {
  clock: "%{hour}h%{minute}",
  withDay: "%{day} à %{clock}",
  withWeekday: "%{day} à %{clock}",
}
const english: LocalTimePatterns = {
  clock: "%{hour}:%{minute}",
  withDay: "%{day}, %{clock}",
  withWeekday: "%{day} %{clock}",
}
const paris = { locale: "fr", timeZone: "Europe/Paris", patterns: french }
const newYork = { locale: "fr", timeZone: "America/New_York", patterns: french }
const nextDay = "2026-10-15T00:00:00Z"
const nextWeek = "2026-10-19T00:00:00Z"

describe("formatLocalTime", () => {
  it("shows the next booster at the reader's local date and time", () => {
    expect(formatLocalTime(nextDay, "datetime", paris)).toBe("15 oct. à 02h00")
  })

  it("takes the local date when it differs from the UTC one", () => {
    expect(formatLocalTime("2026-10-14T23:30:00Z", "datetime", paris)).toBe("15 oct. à 01h30")
  })

  it("follows the reader's zone", () => {
    expect(formatLocalTime(nextDay, "datetime", newYork)).toBe("14 oct. à 20h00")
  })

  it("follows the page's locale", () => {
    expect(formatLocalTime(nextDay, "datetime", { locale: "en", timeZone: "Europe/Paris" })).toBe("Oct 15, 02:00")
  })

  it("adds the year for a date kept on the page", () => {
    expect(formatLocalTime("2026-10-04T07:05:00Z", "date-time-year", paris)).toBe("4 oct. 2026 à 09h05")
    expect(
      formatLocalTime(new Date("2026-10-04T07:05:00Z"), "date-time-year", { locale: "en", timeZone: "Europe/Paris" }),
    ).toBe("Oct 4, 2026, 09:05")
    expect(formatLocalTime("2026-10-04T23:05:00Z", "date-year", paris)).toBe("5 oct. 2026")
    expect(formatLocalTime("2026-10-04T07:05:00Z", "date-year", { locale: "en", timeZone: "Europe/Paris" })).toBe(
      "Oct 4, 2026",
    )
  })

  it("gives the day change as a local time and the week start as a local weekday and time", () => {
    expect(formatLocalTime(nextDay, "time", paris)).toBe("02h00")
    expect(formatLocalTime(nextWeek, "weekday-time", paris)).toBe("lundi à 02h00")
    expect(formatLocalTime(nextWeek, "weekday-time", newYork)).toBe("dimanche à 20h00")
    expect(formatLocalTime(nextWeek, "weekday-time", { locale: "en", timeZone: "Europe/Paris" })).toBe("Monday 02:00")
  })

  it("writes midnight as 00:00, and 00h00 in French", () => {
    expect(formatLocalTime(nextDay, "time", { locale: "en", timeZone: "UTC" })).toBe("00:00")
    expect(formatLocalTime(nextDay, "datetime", { locale: "fr", timeZone: "UTC", patterns: french })).toBe(
      "15 oct. à 00h00",
    )
  })

  it("writes the English page's patterns as Intl does", () => {
    const options = { locale: "en", timeZone: "Europe/Paris", patterns: english }

    expect(formatLocalTime(nextDay, "datetime", options)).toBe("Oct 15, 02:00")
    expect(formatLocalTime(nextWeek, "weekday-time", options)).toBe("Monday 02:00")
  })

  it("reads the patterns the server puts on the page", () => {
    const root = document.createElement("html")
    expect(pagePatterns(root)).toBeUndefined()

    Object.assign(root.dataset, { localTimeClock: "a", localTimeWithDay: "b", localTimeWithWeekday: "c" })

    expect(pagePatterns(root)).toEqual({ clock: "a", withDay: "b", withWeekday: "c" })
  })

  it("gives nothing for an instant or a zone it cannot read", () => {
    expect(formatLocalTime("", "datetime", paris)).toBeNull()
    expect(formatLocalTime("tomorrow", "datetime", paris)).toBeNull()
    expect(formatLocalTime(nextDay, "datetime", { locale: "fr", timeZone: "Mars/Olympus" })).toBeNull()
  })

  it("falls back on the default locale without one", () => {
    expect(formatLocalTime(nextDay, "time", { locale: "", timeZone: "Europe/Paris" })).toBe("02:00")
  })
})

describe("isLocalTimeStyle", () => {
  it("knows the four styles", () => {
    expect(["datetime", "date-time-year", "date-year", "time", "weekday-time"].every(isLocalTimeStyle)).toBe(true)
    expect(isLocalTimeStyle("relative")).toBe(false)
    expect(isLocalTimeStyle("toString")).toBe(false)
  })
})

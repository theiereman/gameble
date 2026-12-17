export type LocalTimeStyle = "datetime" | "date-time-year" | "date-year" | "time" | "weekday-time"

export type LocalTimeZone = { locale: string; timeZone?: string; patterns?: LocalTimePatterns }

const CLOCK = { hour: "2-digit", minute: "2-digit", hourCycle: "h23" } as const

const FORMATS: Record<LocalTimeStyle, Intl.DateTimeFormatOptions> = {
  datetime: { day: "numeric", month: "short", ...CLOCK },
  "date-time-year": { day: "numeric", month: "short", year: "numeric", ...CLOCK },
  "date-year": { day: "numeric", month: "short", year: "numeric" },
  time: CLOCK,
  "weekday-time": { weekday: "long", ...CLOCK },
}

export function isLocalTimeStyle(value: string): value is LocalTimeStyle {
  return Object.hasOwn(FORMATS, value)
}

export type LocalTimePatterns = { clock: string; withDay: string; withWeekday: string }

export function pagePatterns(root: HTMLElement = document.documentElement): LocalTimePatterns | undefined {
  const { localTimeClock, localTimeWithDay, localTimeWithWeekday } = root.dataset
  if (!localTimeClock || !localTimeWithDay || !localTimeWithWeekday) return undefined
  return { clock: localTimeClock, withDay: localTimeWithDay, withWeekday: localTimeWithWeekday }
}

export function formatLocalTime(
  instant: string | Date,
  style: LocalTimeStyle,
  { locale, timeZone, patterns }: LocalTimeZone,
): string | null {
  const date = instant instanceof Date ? instant : new Date(instant)
  if (instant === "" || Number.isNaN(date.getTime())) return null
  try {
    if (patterns) return formatWithPatterns(date, style, locale, patterns, timeZone)
    return new Intl.DateTimeFormat(locale || undefined, { ...FORMATS[style], timeZone }).format(date)
  } catch {
    return null
  }
}

function fill(pattern: string, values: Record<string, string>): string {
  return pattern.replace(/%\{(\w+)\}/g, (_, name: string) => values[name] ?? "")
}

function formatWithPatterns(
  date: Date,
  style: LocalTimeStyle,
  locale: string,
  patterns: LocalTimePatterns,
  timeZone?: string,
): string {
  const { hour, minute, hourCycle, ...day } = FORMATS[style]
  if (hour === undefined) return new Intl.DateTimeFormat(locale || undefined, { ...day, timeZone }).format(date)
  const parts = new Intl.DateTimeFormat(locale || undefined, { hour, minute, hourCycle, timeZone }).formatToParts(date)
  const part = (type: Intl.DateTimeFormatPartTypes): string => parts.find((each) => each.type === type)?.value ?? ""
  const clock = fill(patterns.clock, { hour: part("hour"), minute: part("minute") })
  if (Object.keys(day).length === 0) return clock

  const text = new Intl.DateTimeFormat(locale || undefined, { ...day, timeZone }).format(date)
  return fill("weekday" in day ? patterns.withWeekday : patterns.withDay, { day: text, clock })
}

const DAY = 86_400_000
const DAYS = 7

export type Pace = {
  /** Used against today's cumulative share; 1 = daily pace fully used, may exceed 1. */
  fraction: number
  /** Zero-based day of the week, counted from the weekly reset. */
  dayIndex: number
  /** Ms until the next daily share arrives (the weekly reset itself on the last day). */
  msToNextDay: number
}

/** Port of codenotch's DailyPace: allowed so far = (dayIndex + 1) / 7 of the week. */
export function dailyPace(percentUsed: number, resetsAt: string | undefined, now: number): Pace | null {
  const reset = resetsAt === undefined ? NaN : Date.parse(resetsAt)
  if (!Number.isFinite(reset) || !Number.isFinite(percentUsed) || percentUsed < 0) return null
  const start = reset - DAYS * DAY
  const elapsed = Math.min(Math.max(now - start, 0), DAYS * DAY)
  const dayIndex = Math.min(DAYS - 1, Math.floor(elapsed / DAY))
  const allowed = (dayIndex + 1) / DAYS
  const dayEnd = dayIndex === DAYS - 1 ? reset : start + (dayIndex + 1) * DAY
  return { fraction: percentUsed / 100 / allowed, dayIndex, msToNextDay: Math.max(0, dayEnd - now) }
}

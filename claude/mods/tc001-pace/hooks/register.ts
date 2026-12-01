import type { Register } from 'claude-code'

type Engine = Parameters<Parameters<Parameters<Register>[0]>[1]>[0]

import { dailyPace } from './pace'

// Clock address, reserved on the router.
const HOST = '192.168.10.22'
const W = 32
const SCALE = 1.5 // the bar spans 0..150% so going over the daily pace stays visible
const TICK = Math.round(W / SCALE)

type Weekly = { percentUsed: number; resetsAt?: string }

/** The pushed-app payload for a pace fraction (1 = today's share fully used). */
export function pacePayload(fraction: number) {
  const pct = Math.round(fraction * 100)
  const color = fraction > 1 ? '#FF2020' : fraction >= 0.8 ? '#FFAA00' : '#00CC44'
  const fill = Math.max(1, Math.round((Math.min(fraction, SCALE) / SCALE) * W))
  return {
    text: `${pct}%`,
    textColor: color,
    textAlign: 'center',
    draw: [
      ['rectFill', 0, 7, W, 1, '#060606'], // anything brighter reads as blue-white on these LEDs
      ['rectFill', 0, 7, fill, 1, color],
      ['pixel', TICK, 7, '#AAAAAA'],
    ],
    // Mac asleep or Claude closed: the reading greys out instead of lying.
    lifetimeMs: 6 * 3_600_000,
    lifetimeExpiry: 'mark',
  }
}

async function push($: Engine, weekly: Weekly | undefined) {
  const now = await $.clock.now()
  // A stored reading from a week that has already reset is not today's pace: let the app grey out.
  if (weekly?.resetsAt && Date.parse(weekly.resetsAt) <= now) return
  const pace = weekly && dailyPace(weekly.percentUsed, weekly.resetsAt, now)
  if (!pace) return
  // Away from home the clock is unreachable: the launchd job (bin/tc001-gh) keeps this flag fresh only
  // while the clock answers, so a missing or stale flag means stay silent.
  const home = await $.env.get('HOME')
  const flag = await $.fs.stat(`${home}/.cache/tc001/home`).catch(() => undefined)
  if (!flag || now - flag.mtimeMs > 3 * 60_000) return
  const body = JSON.stringify(pacePayload(pace.fraction))
  // shortcut: HttpInit has no timeout, so a dead clock holds this call; it runs after next(e), off the hook path.
  await $.http.fetch(`http://${HOST}/api/v1/apps/pushed/pace`, {
    method: 'PUT',
    headers: { 'Content-Type': 'application/json' },
    body,
  }).catch(() => {})
}

let tick: { cancel(): void } | undefined

export const register: Register = on => {
  const weeklyOf = (limits: { kind: string; percentUsed: number; resetsAt?: string }[]) =>
    limits.find(l => l.kind === 'seven_day')

  on('session.start', async ($, e, next) => {
    const result = await next(e)
    try {
      const { rateLimits } = await $.session.usage()
      const weekly = weeklyOf(rateLimits) ?? ((await $.store.get('weekly')) as Weekly | undefined)
      if (weekly) await $.store.set('weekly', weekly)
      void push($, weekly)
      // The pace moves with the clock too (a new daily share at midnight of the window). One timer only.
      tick?.cancel()
      tick = $.clock.every(15 * 60_000, async () => push($, (await $.store.get('weekly')) as Weekly | undefined))
    } catch {}
    return result
  })

  on('session.measure', async ($, e, next) => {
    if (e.changed.includes('rateLimits')) {
      const weekly = weeklyOf(e.rateLimits)
      if (weekly) {
        await $.store.set('weekly', weekly)
        void push($, weekly)
      }
    }
    return next(e)
  })
}

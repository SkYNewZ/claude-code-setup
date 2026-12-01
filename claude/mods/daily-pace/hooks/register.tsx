import { atom, read, update } from 'claude-code'
import type { Register } from 'claude-code'

import { dailyPace } from './pace'

const limits = atom({ plugin: 'daily-pace', key: 'limits' } as const, [])

// Mid-tone colors that read on both light and dark: an Svg is an image and cannot follow the theme.
const GREEN = '#30a46c'
const AMBER = '#f5a524'
const RED = '#e5484d'
const NEUTRAL = '#8e8e93'

const BAR_W = 168
const BAR_H = 8
const SCALE = 1.5 // the track spans 0..150% so going over the daily pace stays visible
const TICK_X = Math.round(BAR_W / SCALE)

function hm(ms: number): string {
  const m = Math.round(ms / 60_000)
  return m >= 60 ? `${Math.floor(m / 60)}h${String(m % 60).padStart(2, '0')}` : `${m}min`
}

function barSvg(fraction: number, color: string): string {
  const w = Math.max(BAR_H, Math.round((Math.min(fraction, SCALE) / SCALE) * BAR_W))
  return (
    `<svg xmlns="http://www.w3.org/2000/svg" width="${BAR_W}" height="${BAR_H + 6}" viewBox="0 0 ${BAR_W} ${BAR_H + 6}">` +
    `<rect y="3" width="${BAR_W}" height="${BAR_H}" rx="${BAR_H / 2}" fill="${NEUTRAL}" opacity="0.22"/>` +
    `<rect y="3" width="${w}" height="${BAR_H}" rx="${BAR_H / 2}" fill="${color}"/>` +
    `<rect x="${TICK_X - 1}" y="0" width="2" height="${BAR_H + 6}" rx="1" fill="${NEUTRAL}" opacity="0.8"/>` +
    `</svg>`
  )
}

// Seven pips, one per day of the weekly window; the current day is accented.
function daysSvg(dayIndex: number, color: string): string {
  const pip = (i: number) =>
    `<rect x="${i * 10}" y="3" width="7" height="7" rx="2" fill="${i === dayIndex ? color : NEUTRAL}" opacity="${i === dayIndex ? 1 : i < dayIndex ? 0.5 : 0.2}"/>`
  return `<svg xmlns="http://www.w3.org/2000/svg" width="67" height="13" viewBox="0 0 67 13">${[0, 1, 2, 3, 4, 5, 6].map(pip).join('')}</svg>`
}


export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    // seed the pace: a reload keeps no limits until the next whole-point move
    try {
      const { rateLimits } = await $.session.usage()
      await update($, limits, () => rateLimits)
    } catch {}

    return next(e)
  })

  on('session.measure', async ($, e, next) => {
    if (e.changed.includes('rateLimits')) await update($, limits, () => e.rateLimits)

    return next(e)
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    // shortcut: desktop only; drop this test to get the band in the terminal too
    if (e.surface !== 'desktop' || e.props.hasSurvey) return next(e)

    const weekly = (await read($, limits)).find(l => l.kind === 'seven_day')
    const pace = weekly && dailyPace(weekly.percentUsed, weekly.resetsAt, await $.clock.now())
    const { Box, Text, Svg } = $.ui.resolve(e)

    return pace && weekly ? (
        (() => {
          const pct = Math.round(pace.fraction * 100)
          const color = pace.fraction > 1 ? RED : pace.fraction >= 0.8 ? AMBER : GREEN
          const theme = pace.fraction > 1 ? 'error' : pace.fraction >= 0.8 ? 'warning' : 'success'

          return (
            <Box alignItems="center" gap={2} paddingX={1}>
              <Text dimColor>Rythme du jour</Text>
              <Svg source={barSvg(pace.fraction, color)} alt={`Rythme journalier ${pct}%`} width={BAR_W} height={BAR_H + 6} />
              <Text color={theme} weight="bold">
                {pct}%
              </Text>
              <Text dimColor>·</Text>
              <Text dimColor>Semaine {Math.round(weekly.percentUsed)}%</Text>
              <Svg source={daysSvg(pace.dayIndex, color)} alt={`Jour ${pace.dayIndex + 1} sur 7`} width={67} height={13} />
              <Text dimColor>part suivante dans {hm(pace.msToNextDay)}</Text>
            </Box>
          )
        })()
      ) : (
        <Box paddingX={1}>
          <Text dimColor>Rythme du jour · quotas disponibles après la première réponse</Text>
        </Box>
      )
  }).catch(($, e, next) => next(e))
}

import { expect, test } from 'claude-code/testing'

import { dailyPace } from './pace'

const DAY = 86_400_000
const reset = '2026-11-05T00:00:00Z'
const start = Date.parse(reset) - 7 * DAY

test('day 1: 10% of the week is 70% of the first share', async () => {
  const p = dailyPace(10, reset, start + 1000)!
  expect(p.dayIndex).toBe(0)
  expect(Math.round(p.fraction * 100)).toBe(70)
})

test('day 3 and over budget goes past 100%', async () => {
  const p = dailyPace(60, reset, start + 2.5 * DAY)!
  expect(p.dayIndex).toBe(2)
  expect(Math.round(p.fraction * 100)).toBe(140)
})

test('last day counts down to the reset, no reading without reset', async () => {
  expect(dailyPace(50, reset, Date.parse(reset) - 3_600_000)!.msToNextDay).toBe(3_600_000)
  expect(dailyPace(50, undefined, 0)).toBeNull()
})

import { expect, test } from 'claude-code/testing'

import { pacePayload } from './register'

test('under pace: green, bar below the 100% tick', async () => {
  const p = pacePayload(0.5)
  expect(p.text).toBe('50%')
  expect(p.textColor).toBe('#00CC44')
  expect(p.draw[1][3]).toBe(11) // 0.5 / 1.5 * 32
})

test('near pace amber, over pace red with the bar capped at the panel', async () => {
  expect(pacePayload(0.9).textColor).toBe('#FFAA00')
  const over = pacePayload(2)
  expect(over.textColor).toBe('#FF2020')
  expect(over.draw[1][3]).toBe(32)
  expect(JSON.stringify(over)).not.toContain('sound')
})

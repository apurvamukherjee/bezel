import assert from 'node:assert/strict'
import { test } from 'node:test'
import { isMuteTap, toggleMute } from './pad.ts'

test('one tap does nothing, two quick taps mute', () => {
  assert.equal(isMuteTap(1, 1000, -Infinity), false)
  assert.equal(isMuteTap(1, 1300, 1000), true)
  assert.equal(isMuteTap(1, 1500, 1000), false)
})

test('one key press is enough', () => {
  assert.equal(isMuteTap(0, 1000, -Infinity), true)
})

test('unmuting brings the old volume back', () => {
  const muted = toggleMute(13, 8)
  assert.deepEqual(muted, { volume: 0, restore: 13 })
  assert.equal(toggleMute(muted.volume, muted.restore).volume, 13)
})

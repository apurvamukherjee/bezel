import assert from 'node:assert/strict'
import { test } from 'node:test'
import { EdgeRecognizer, StepMapper, SURFACE } from './recognizer.ts'

const right = SURFACE.w - 2
const middle = SURFACE.h / 2

test('a slide along the edge counts, and reports how far it went', () => {
  const recognizer = new EdgeRecognizer()
  recognizer.frame(0, { x: right, y: 20 })
  assert.deepEqual(recognizer.frame(16, { x: right, y: 24 }), { type: 'slide-began', edge: 'right' })
  assert.deepEqual(recognizer.frame(32, { x: right, y: 34 }), { type: 'slide-moved', edge: 'right', travel: 10 })
  assert.deepEqual(recognizer.frame(48, null), { type: 'slide-ended', edge: 'right' })
})

test('an inward swipe and a touch in the middle are left alone', () => {
  const recognizer = new EdgeRecognizer()
  recognizer.frame(0, { x: right, y: middle })
  assert.deepEqual(recognizer.frame(16, { x: right - 8, y: middle }), { type: 'rejected' })
  recognizer.frame(32, null)
  assert.equal(recognizer.frame(48, { x: 70, y: middle }), null)
  assert.equal(recognizer.phase, 'ignoring')
})

test('two quick taps on a corner make a double-tap, two slow ones do not', () => {
  const recognizer = new EdgeRecognizer({ corners: ['top-right'] })
  const corner = { x: SURFACE.w - 3, y: SURFACE.h - 3 }
  const tap = (time: number) => {
    recognizer.frame(time, corner)
    return recognizer.frame(time + 60, null)?.type
  }
  assert.equal(tap(0), 'tap')
  assert.equal(tap(200), 'double-tap')
  assert.equal(tap(2000), 'tap')
  assert.equal(tap(3000), 'tap')
})

test('a finger resting in a corner is held once, and lifting it is no tap', () => {
  const corner = { x: 3, y: SURFACE.h - 3 }
  const recognizer = new EdgeRecognizer({ corners: ['top-left'], holds: ['top-left'] })
  recognizer.frame(0, corner)
  assert.equal(recognizer.frame(300, corner), null)
  assert.deepEqual(recognizer.frame(450, corner), { type: 'held', corner: 'top-left' })
  assert.equal(recognizer.frame(900, corner), null)
  assert.equal(recognizer.frame(910, null), null)
})

test('sixteen steps take just over half the edge, and resting never flips one', () => {
  const mapper = new StepMapper('right')
  assert.equal(mapper.steps(SURFACE.h * 0.55), 16)
  assert.equal(mapper.steps(SURFACE.h * 0.55 - mapper.stepTravel * 0.6), 0)
  assert.equal(mapper.steps(0), -16)
})

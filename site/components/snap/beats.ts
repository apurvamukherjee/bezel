import type { Target } from './controller'

/** The swipes the scroll plays: which way the fingers go, and how many times that way so far. */
export const BEATS: { target: Target; times: number; towards: [x: number, y: number]; far?: number }[] = [
  { target: 'fill', times: 0, towards: [0, -1] },
  { target: 'left', times: 0, towards: [-1, 0] },
  { target: 'left', times: 1, towards: [-1, 0] },
  { target: 'left', times: 2, towards: [-1, 0] },
  { target: 'topRight', times: 0, towards: [0.7, -0.7] },
  { target: 'throw', times: 0, towards: [1, 0], far: 150 },
]

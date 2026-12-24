export type Scene = 'idle' | 'volume' | 'brightness' | 'keys' | 'tracks' | 'apps' | 'mission' | 'mute'

/** The order the scroll plays them in, and how many window heights each one takes. */
export const SCENES: { name: Scene; length: number }[] = [
  { name: 'idle', length: 0.45 },
  { name: 'volume', length: 0.95 },
  { name: 'brightness', length: 0.9 },
  { name: 'keys', length: 0.9 },
  { name: 'tracks', length: 0.95 },
  { name: 'apps', length: 0.9 },
  { name: 'mission', length: 0.7 },
  { name: 'mute', length: 0.7 },
]

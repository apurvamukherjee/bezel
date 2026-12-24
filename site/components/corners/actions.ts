/** Every action the app offers for a corner, in its own order. */
export const ACTIONS = [
  { id: 'missionControl', name: 'Mission Control', glyph: 'mission', colour: '#ff5a1f' },
  { id: 'mute', name: 'Mute', glyph: 'speaker-off', colour: '#6f42ff' },
  { id: 'muteMic', name: 'Mute microphone', glyph: 'mic-off', colour: '#ff3d7f' },
  { id: 'switchOutput', name: 'Switch sound output', glyph: 'output', colour: '#01ab9d' },
  { id: 'playPause', name: 'Play or pause', glyph: 'play', colour: '#f5bc00' },
  { id: 'nextTrack', name: 'Next track', glyph: 'next', colour: '#54b2f4' },
  { id: 'appWindows', name: 'App windows', glyph: 'windows', colour: '#bff42c' },
  { id: 'showDesktop', name: 'Show desktop', glyph: 'desktop', colour: '#5b7cff' },
  { id: 'spotlight', name: 'Spotlight', glyph: 'search', colour: '#f1efea' },
  { id: 'screenshot', name: 'Screenshot', glyph: 'shot', colour: '#ff8db8' },
  { id: 'lockScreen', name: 'Lock screen', glyph: 'lock', colour: '#ff9a3d' },
  { id: 'sleepDisplay', name: 'Sleep display', glyph: 'moon', colour: '#9d86ff' },
  { id: 'shortcut', name: 'Run a shortcut', glyph: 'command', colour: '#38d39f' },
  { id: 'openApp', name: 'Open an app', glyph: 'grid', colour: '#ffd257' },
  { id: 'openLink', name: 'Open a link', glyph: 'link', colour: '#7be0f0' },
] as const
export type Action = (typeof ACTIONS)[number]['id']
export const nameOf = (action?: Action) => ACTIONS.find(({ id }) => id === action)?.name ?? 'Nothing'

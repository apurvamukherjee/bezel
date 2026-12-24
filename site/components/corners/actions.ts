/** Every action the app offers for a corner: Sources/BezelCore/Settings/CornerAction.swift. */
export const ACTIONS = [
  { id: 'missionControl', name: 'Mission Control', glyph: 'mission', colour: '#ff5a1f' },
  { id: 'mute', name: 'Mute', glyph: 'speaker-off', colour: '#6f42ff' },
  { id: 'muteMic', name: 'Mute microphone', glyph: 'mic-off', colour: '#ff3d7f' },
  { id: 'switchOutput', name: 'Switch sound output', glyph: 'output', colour: '#01ab9d' },
  { id: 'playPause', name: 'Play or pause', glyph: 'play', colour: '#f5bc00' },
  { id: 'nextTrack', name: 'Next track', glyph: 'next', colour: '#54b2f4' },
  { id: 'previousTrack', name: 'Previous track', glyph: 'previous', colour: '#ff8a5c' },
  { id: 'appWindows', name: 'App windows', glyph: 'windows', colour: '#bff42c' },
  { id: 'showDesktop', name: 'Show desktop', glyph: 'desktop', colour: '#5b7cff' },
  { id: 'spotlight', name: 'Spotlight', glyph: 'search', colour: '#f1efea' },
  { id: 'emoji', name: 'Emoji & Symbols', glyph: 'face', colour: '#ffd257' },
  { id: 'fillWindow', name: 'Fill the screen', glyph: 'whole', colour: '#38d39f' },
  { id: 'leftHalf', name: 'Left half', glyph: 'left-half', colour: '#54b2f4' },
  { id: 'rightHalf', name: 'Right half', glyph: 'right-half', colour: '#9d86ff' },
  { id: 'screenshot', name: 'Screenshot', glyph: 'shot', colour: '#ff8db8' },
  { id: 'copyArea', name: 'Copy part of the screen', glyph: 'copy', colour: '#ff3d7f' },
  { id: 'keepAwake', name: 'Keep this Mac awake', glyph: 'cup', colour: '#ff5a1f' },
  { id: 'darkMode', name: 'Light or Dark', glyph: 'contrast', colour: '#f1efea' },
  { id: 'lockScreen', name: 'Lock screen', glyph: 'lock', colour: '#ff9a3d' },
  { id: 'sleepDisplay', name: 'Sleep display', glyph: 'moon', colour: '#9d86ff' },
  { id: 'keys', name: 'Press keys', glyph: 'command', colour: '#bff42c' },
  { id: 'shortcut', name: 'Run a shortcut', glyph: 'layers', colour: '#38d39f' },
  { id: 'openApp', name: 'Open an app', glyph: 'grid', colour: '#ffd257' },
  { id: 'openLink', name: 'Open a link', glyph: 'link', colour: '#7be0f0' },
] as const
export type Action = (typeof ACTIONS)[number]['id']
export const nameOf = (action?: Action) => ACTIONS.find(({ id }) => id === action)?.name ?? 'Nothing'

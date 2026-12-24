export const STEPS = 16

const DOUBLE_TAP_MS = 400

// A click's detail is 0 when it came from Enter or Space, where one press is enough.
export const isMuteTap = (detail: number, now: number, lastTap: number) =>
  detail === 0 || now - lastTap <= DOUBLE_TAP_MS

export const toggleMute = (volume: number, restore: number) =>
  volume > 0 ? { volume: 0, restore: volume } : { volume: restore, restore }

import { reduced } from './dom'

/** Plays a film, silent if the browser refuses it with sound. Answers whether the sound stayed on. */
export async function play(film: HTMLVideoElement): Promise<boolean> {
  try {
    await film.play()
  } catch (error) {
    if (!(error instanceof DOMException)) throw error
    // Paused before it got going, which is what whoever paused it wanted.
    if (error.name === 'AbortError') return !film.muted
    if (error.name !== 'NotAllowedError') throw error
    // Low Power Mode refuses even silent films. The still and the play edge are still there.
    if (film.muted) return false
    film.muted = true
    await play(film)
  }
  return !film.muted
}

/** For visitors who asked for less motion, or for less data. */
export const prefersStill = () => reduced() || Boolean((navigator as Navigator & { connection?: { saveData?: boolean } }).connection?.saveData)

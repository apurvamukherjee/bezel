export async function play(film: HTMLVideoElement): Promise<void> {
  try {
    await film.play()
  } catch (error) {
    if (!(error instanceof DOMException)) throw error
    // Paused before it got going, which is what whoever paused it wanted.
    if (error.name === 'AbortError') return
    if (error.name !== 'NotAllowedError') throw error
    // Low Power Mode refuses even silent films. The poster and the play edge are still there.
    if (film.muted) return
    film.muted = true
    await play(film)
  }
}

export const prefersStill = () => matchMedia('(prefers-reduced-motion: reduce)').matches

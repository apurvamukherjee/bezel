// Three sixteen-step loops, made on the spot, so the right edge has something real to
// turn up. Nothing is created until someone asks for sound.
const BPM = 100
const STEP = 60 / BPM / 4
const A_FLAT = 207.65
const note = (semitones: number) => A_FLAT * 2 ** (semitones / 12)

type Song = { lead: (number | null)[]; bass: (number | null)[]; wave: OscillatorType }
// Semitones above A flat, one per sixteenth; null rests.
const _ = null
const SONGS: Song[] = [
  { lead: [0, _, 7, _, 12, _, 7, 14, _, 12, _, 7, 4, _, 7, _], bass: [-24, _, _, _, -24, _, _, -12, _, _, -19, _, -19, _, _, _], wave: 'triangle' },
  { lead: [0, 2, 4, 7, 9, 12, 14, 16, 19, 16, 14, 12, 9, 7, 4, 2], bass: [-24, _, -12, _, -27, _, -15, _, -19, _, -7, _, -17, _, -5, _], wave: 'sine' },
  { lead: [12, _, _, 11, _, _, 7, _, 4, _, _, 7, _, _, 2, _], bass: [-20, _, _, _, _, _, -20, _, -24, _, _, _, _, _, -17, _], wave: 'triangle' },
]

let context: AudioContext
let volume: GainNode
let ticks: GainNode
let on = false
let near = true
let song = SONGS[0]
let level = 0.5
let step = 0
let due = 0
let timer = 0

function pluck(frequency: number, time: number, { wave, gain, length }: { wave: OscillatorType; gain: number; length: number }) {
  const oscillator = context.createOscillator()
  const envelope = context.createGain()
  oscillator.type = wave
  oscillator.frequency.value = frequency
  envelope.gain.setValueAtTime(0, time)
  envelope.gain.linearRampToValueAtTime(gain, time + 0.006)
  envelope.gain.exponentialRampToValueAtTime(0.0001, time + length)
  oscillator.connect(envelope).connect(volume)
  oscillator.start(time)
  oscillator.stop(time + length)
}

function schedule() {
  while (due < context.currentTime + 0.2) {
    const { lead, bass, wave } = song
    const high = lead[step]
    const low = bass[step]
    if (high !== null) pluck(note(high), due, { wave, gain: 0.2, length: 0.42 })
    if (low !== null) pluck(note(low), due, { wave: 'sine', gain: 0.4, length: 0.5 })
    if (step % 4 === 2) pluck(note(36), due, { wave: 'square', gain: 0.012, length: 0.04 })
    step = (step + 1) % 16
    due += STEP
  }
}

const settle = () => {
  if (on) void (document.hidden ? context.suspend() : context.resume())
}
// The tune belongs to the first trackpad, so it fades once that one is scrolled away. Ticks stay.
const mix = () => volume?.gain.setTargetAtTime(near ? level ** 2 * 0.7 : 0, context.currentTime, near ? 0.015 : 0.25)

export const sound = {
  toggle() {
    on = !on
    if (on && !context) {
      context = new AudioContext()
      document.addEventListener('visibilitychange', settle)
      volume = context.createGain()
      ticks = context.createGain()
      ticks.gain.value = 0.05
      volume.connect(context.destination)
      ticks.connect(context.destination)
    }
    if (on) {
      void context.resume()
      due = context.currentTime + 0.06
      mix()
      timer = window.setInterval(schedule, 60)
    } else {
      clearInterval(timer)
      void context.suspend()
    }
    return on
  },
  near(value: boolean) {
    near = value
    mix()
  },
  level(value: number) {
    level = value
    mix()
  },
  track(index: number) {
    if (song === SONGS[index]) return
    song = SONGS[index]
    step = 0
  },
  /** One haptic tick, as something to hear. */
  tick() {
    if (!on) return
    const oscillator = context.createOscillator()
    const envelope = context.createGain()
    const now = context.currentTime
    oscillator.type = 'square'
    oscillator.frequency.value = 1900
    envelope.gain.setValueAtTime(1, now)
    envelope.gain.exponentialRampToValueAtTime(0.001, now + 0.012)
    oscillator.connect(envelope).connect(ticks)
    oscillator.start(now)
    oscillator.stop(now + 0.014)
  },
}

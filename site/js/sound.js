// Three sixteen-step loops, made on the spot, so the right edge has something real to
// turn up. Nothing is created until someone asks for sound.
const BPM = 100;
const STEP = 60 / BPM / 4;
const A_FLAT = 207.65;
const note = (semitones) => A_FLAT * 2 ** (semitones / 12);

// Semitones above A flat, one per sixteenth; null rests.
const _ = null;
const SONGS = [
  { lead: [0, _, 7, _, 12, _, 7, 14, _, 12, _, 7, 4, _, 7, _], bass: [-24, _, _, _, -24, _, _, -12, _, _, -19, _, -19, _, _, _], wave: "triangle" },
  { lead: [0, 2, 4, 7, 9, 12, 14, 16, 19, 16, 14, 12, 9, 7, 4, 2], bass: [-24, _, -12, _, -27, _, -15, _, -19, _, -7, _, -17, _, -5, _], wave: "sine" },
  { lead: [12, _, _, 11, _, _, 7, _, 4, _, _, 7, _, _, 2, _], bass: [-20, _, _, _, _, _, -20, _, -24, _, _, _, _, _, -17, _], wave: "triangle" },
];

let context = null;
let volume = null;
let ticks = null;
let on = false;
let near = true;
let song = SONGS[0];
let level = 0.5;
let step = 0;
let due = 0;
let timer = 0;

function pluck(frequency, time, { wave, gain, length }) {
  const oscillator = context.createOscillator();
  const envelope = context.createGain();
  oscillator.type = wave;
  oscillator.frequency.value = frequency;
  envelope.gain.setValueAtTime(0, time);
  envelope.gain.linearRampToValueAtTime(gain, time + 0.006);
  envelope.gain.exponentialRampToValueAtTime(0.0001, time + length);
  oscillator.connect(envelope).connect(volume);
  oscillator.start(time);
  oscillator.stop(time + length);
}

function schedule() {
  while (due < context.currentTime + 0.2) {
    const { lead, bass, wave } = song;
    if (lead[step] !== null) pluck(note(lead[step]), due, { wave, gain: 0.2, length: 0.42 });
    if (bass[step] !== null) pluck(note(bass[step]), due, { wave: "sine", gain: 0.4, length: 0.5 });
    if (step % 4 === 2) pluck(note(36), due, { wave: "square", gain: 0.012, length: 0.04 });
    step = (step + 1) % 16;
    due += STEP;
  }
}

// Quiet while the tab is hidden or the trackpad that sets the volume is scrolled away.
const settle = () => on && (near && !document.hidden ? context.resume() : context.suspend());
document.addEventListener("visibilitychange", settle);

export const sound = {
  toggle() {
    on = !on;
    if (on && !context) {
      context = new AudioContext();
      volume = context.createGain();
      ticks = context.createGain();
      ticks.gain.value = 0.05;
      volume.connect(context.destination);
      ticks.connect(context.destination);
    }
    if (on) {
      context.resume();
      due = context.currentTime + 0.06;
      this.level(level);
      timer = setInterval(schedule, 60);
    } else {
      clearInterval(timer);
      context.suspend();
    }
    return on;
  },
  near(value) {
    near = value;
    settle();
  },
  level(value) {
    level = value;
    volume?.gain.setTargetAtTime(value ** 2 * 0.7, context.currentTime, 0.015);
  },
  track(index) {
    song = SONGS[index];
    step = 0;
  },
  /** One haptic tick, as something to hear. */
  tick() {
    if (!on) return;
    const oscillator = context.createOscillator();
    const envelope = context.createGain();
    const now = context.currentTime;
    oscillator.type = "square";
    oscillator.frequency.value = 1900;
    envelope.gain.setValueAtTime(1, now);
    envelope.gain.exponentialRampToValueAtTime(0.001, now + 0.012);
    oscillator.connect(envelope).connect(ticks);
    oscillator.start(now);
    oscillator.stop(now + 0.014);
  },
};

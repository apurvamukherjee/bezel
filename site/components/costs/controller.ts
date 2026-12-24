// A trace that only moves when something does, which is the whole idea of the app. There is no
// loop here: one scroll or one move of the pointer draws one tick, and then nothing runs.
import { $, clamp, whenResized, whenSeen } from '../../lib/dom'

export function costs(root: HTMLElement, signal: AbortSignal) {
  const canvas = $<HTMLCanvasElement>('canvas', root)
  const quiet = $('[data-quiet]', root)
  const context = canvas.getContext('2d')
  if (!context) return
  let ticks: number[] = []
  let near = false
  let last: { x: number; y: number } | null = null
  let scrolled = scrollY
  let timer = 0

  function draw() {
    if (!context) return
    const { width, height } = canvas
    const step = width / ticks.length
    const middle = height * 0.6
    const thick = 4 * devicePixelRatio
    context.clearRect(0, 0, width, height)
    context.fillStyle = context.strokeStyle = getComputedStyle(canvas).color
    // Safari draws nothing for a stroke that is perfectly flat.
    if (!ticks.some(Boolean)) return context.fillRect(0, middle - thick / 2, width, thick)
    context.beginPath()
    context.moveTo(0, middle)
    ticks.forEach((tick, index) => {
      const x = index * step
      if (!tick) return context.lineTo(x + step, middle)
      context.lineTo(x + step * 0.3, middle - tick * height * 0.52)
      context.lineTo(x + step * 0.6, middle + tick * height * 0.3)
      context.lineTo(x + step, middle)
    })
    context.lineWidth = thick
    context.lineJoin = 'round'
    context.stroke()
  }
  whenResized(canvas, signal, () => {
    canvas.width = canvas.clientWidth * devicePixelRatio
    canvas.height = canvas.clientHeight * devicePixelRatio
    const wanted = Math.round(canvas.clientWidth / 11)
    ticks = [...Array<number>(Math.max(wanted - ticks.length, 0)).fill(0), ...ticks.slice(-wanted)]
    draw()
  })
  whenSeen(canvas, signal, (seen) => (near = seen))

  function beat(moved: number) {
    if (!near || !moved) return
    ticks.push(clamp(0.1 + moved / 60, 0, 1))
    ticks.shift()
    quiet.textContent = 'it moves while you do'
    draw()
    clearTimeout(timer)
    timer = window.setTimeout(() => {
      ticks.fill(0)
      quiet.textContent = 'you stopped, so it stopped'
      draw()
    }, 420)
  }
  addEventListener(
    'scroll',
    () => {
      beat(Math.abs(scrollY - scrolled))
      scrolled = scrollY
    },
    { passive: true, signal },
  )
  root.addEventListener(
    'pointermove',
    (event) => {
      beat(last ? Math.hypot(event.clientX - last.x, event.clientY - last.y) : 0)
      last = { x: event.clientX, y: event.clientY }
    },
    { signal },
  )
  signal.addEventListener('abort', () => clearTimeout(timer))
}

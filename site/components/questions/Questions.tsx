import type { ReactNode } from 'react'
import { repo } from '../../base'
import './questions.css'

const ASKED: [question: string, answer: ReactNode][] = [
  ['Will it get in the way of normal trackpad use?', 'It shouldn’t. A slide has to start inside a thin band at the edge and run along it. Anything else, including a swipe that crosses the edge, passes straight through. You can make the band as thin as 3 mm.'],
  ['Which Macs does it run on?', 'Any Mac with Apple silicon on macOS 14 or later, with its own trackpad or a Magic Trackpad. Magic Mouse is optional.'],
  ['Why does it need Accessibility?', 'Volume, brightness and the keyboard light work without it. macOS asks for it before any app can press keys for you, which tracks, tabs, apps and many corners need, and before one can hold the pointer still while you slide. bezel has no network code, so nothing it sees can leave your Mac.'],
  ['Can it do something else in one app?', 'Yes. Give any app edges of its own, or leave the trackpad alone there. Browsers get tabs on the top edge without being asked, Figma, Preview and Sketch get zoom, and IINA gets seeking.'],
  ['Why does macOS block it the first time?', 'This early build isn’t notarized by Apple yet. Open it once, then click Open Anyway in System Settings, under Privacy & Security.'],
  ['Does it work with MonitorControl, BetterDisplay or f.lux?', 'Yes. It leaves external monitors to MonitorControl or BetterDisplay when one of them is running, and leaves the screen’s colours to f.lux.'],
  [
    'What does it cost?',
    <>
      Nothing. It’s free and open source under the MIT license, and <a href={repo}>all of it is on GitHub</a>.
    </>,
  ],
]

export const Questions = () => (
  <section className="section questions">
    <h2 className="big thickens">questions.</h2>
    <div>
      {ASKED.map(([question, answer]) => (
        <details key={question} name="questions">
          <summary>
            {question}
            <i aria-hidden="true" />
          </summary>
          <p>{answer}</p>
        </details>
      ))}
    </div>
  </section>
)

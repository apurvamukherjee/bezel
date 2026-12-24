import { Cover, Mark } from './Glyphs'
import { Steps } from './Steps'

const Lights = ({ title }: { title: string }) => (
  <header>
    <i />
    <i />
    <i />
    <span>{title}</span>
  </header>
)

/** The desktop on the laptop and the smaller one by the corners: a wallpaper and three windows. */
export const Desktop = () => (
  <>
    <div className="paper">
      <Steps count={6} />
    </div>
    <div className="windows">
      <div className="win code">
        <Lights title="StepMapper.swift" />
        <pre>
          <s>public mutating func</s> steps(<s>for</s> travel: Double) -&gt; Int {'{\n  '}
          <s>let</s> position = travel / stepTravel{'\n  '}
          <s>let</s> threshold = <u>0.5</u> + hysteresis / <u>2</u>
          {'\n  '}
          <s>let</s> before = index
        </pre>
      </div>
      <div className="win page">
        <Lights title="bezel" />
        <Mark />
        <strong>bezel</strong>
        <small>your trackpad has edges.</small>
      </div>
      <div className="win tune">
        <Lights title="Music" />
        <Cover />
        <strong>Right Edge</strong>
        <small>bezel sessions</small>
      </div>
    </div>
  </>
)

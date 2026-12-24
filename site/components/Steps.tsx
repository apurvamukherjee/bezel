import { vars } from '../lib/dom'

/** `count` empty elements that know their number, for bars, rings and windows drawn in CSS. */
export const Steps = ({ count }: { count: number }) => Array.from({ length: count }, (_, i) => <i key={i} style={vars({ '--i': i })} />)

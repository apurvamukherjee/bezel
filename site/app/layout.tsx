import type { Metadata, Viewport } from 'next'
import localFont from 'next/font/local'
import type { ReactNode } from 'react'
import { base } from '../base'
import './globals.css'

const mona = localFont({
  src: './fonts/mona-sans.woff2',
  weight: '200 900',
  declarations: [{ prop: 'font-stretch', value: '75% 125%' }],
  variable: '--mona',
  adjustFontFallback: false,
})

const title = 'bezel: your trackpad has edges'
const says = 'Slide them for volume, brightness or any job you pick. Double-tap a corner, or hold it, for anything.'

export const metadata: Metadata = {
  metadataBase: new URL(`https://${process.env.VERCEL_PROJECT_PRODUCTION_URL ?? 'apurvamukherjee.github.io'}`),
  title,
  description: 'Slide the edges of your Mac’s trackpad for volume, brightness, the keyboard light or any job you pick. Double-tap a corner, or hold it, for anything. Free and open source.',
  alternates: { canonical: `${base}/` },
  openGraph: { title, description: says, url: `${base}/`, type: 'website' },
  twitter: { card: 'summary_large_image' },
}

export const viewport: Viewport = { themeColor: '#0a0a0b', viewportFit: 'cover' }

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en" className={mona.variable}>
      <body>{children}</body>
    </html>
  )
}

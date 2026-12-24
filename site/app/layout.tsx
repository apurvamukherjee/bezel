import type { Metadata, Viewport } from 'next'
import type { ReactNode } from 'react'
import './globals.css'

const title = 'bezel: your trackpad has edges'

export const metadata: Metadata = {
  metadataBase: new URL(`https://${process.env.VERCEL_PROJECT_PRODUCTION_URL ?? 'apurvamukherjee.github.io'}`),
  title,
  description: "Slide the edges of your Mac's trackpad for volume, brightness and the keyboard light. Double-tap a corner for anything. Free and open source.",
  openGraph: { title, description: 'Slide them for volume, brightness and the keyboard light. Double-tap a corner for anything.' },
  twitter: { card: 'summary_large_image' },
}

export const viewport: Viewport = { themeColor: '#f54813' }

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  )
}

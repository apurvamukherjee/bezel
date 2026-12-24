'use client'

// The newest version, straight from GitHub. The page already reads right without it:
// the buttons lead to the latest release, and no version is claimed until one is known.
import { useEffect, useState } from 'react'

const LATEST = 'https://api.github.com/repos/apurvamukherjee/bezel/releases/latest'

interface Answer {
  tag_name: string
  published_at: string
  assets: { name: string; size: number; browser_download_url: string }[]
}
export interface Release {
  url: string
  says: string
}

async function ask(): Promise<Release> {
  const response = await fetch(LATEST, { headers: { Accept: 'application/vnd.github+json' } })
  if (!response.ok) throw new Error(`GitHub answered ${response.status}`)
  const { tag_name: tag, published_at: published, assets } = (await response.json()) as Answer
  const dmg = assets.find(({ name }) => name.endsWith('.dmg'))
  if (!dmg) throw new Error('the latest release has no DMG')
  const day = new Date(published).toLocaleDateString('en', { day: 'numeric', month: 'short', year: 'numeric' })
  return { url: dmg.browser_download_url, says: `Version ${tag.replace(/^v/, '')}, ${(dmg.size / 1e6).toFixed(1)} MB, ${day}` }
}

let latest: Promise<Release> | undefined

export function useRelease() {
  const [release, setRelease] = useState<Release | null>(null)
  useEffect(() => {
    let here = true
    latest ??= ask()
    latest.then((found) => here && setRelease(found)).catch((error: Error) => console.info(`Latest version not shown: ${error.message}`))
    return () => {
      here = false
    }
  }, [])
  return release
}

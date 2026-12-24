import type { NextConfig } from 'next'

// GitHub Pages serves the repo under /bezel. Vercel serves the site at the root of its address.
const base = process.env.VERCEL ? '' : '/bezel'

const config: NextConfig = {
  output: 'export',
  basePath: base,
  env: { NEXT_PUBLIC_BASE_PATH: base },
  // A stray lockfile in a parent folder would otherwise be taken for the workspace root.
  turbopack: { root: import.meta.dirname },
}

export default config

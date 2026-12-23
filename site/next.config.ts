import type { NextConfig } from 'next'
import { base } from './base'

const config: NextConfig = {
  output: 'export',
  basePath: base,
  // A stray lockfile in a parent folder would otherwise be taken for the workspace root.
  turbopack: { root: import.meta.dirname },
}

export default config

'use client'

import { useEffect, useRef } from 'react'

/**
 * Hands a section's element to the code that runs it. Trackpad work happens once a frame, so
 * it writes custom properties straight to the page and never asks React to render.
 */
export function useController<T extends HTMLElement>(run: (root: T, signal: AbortSignal) => void) {
  const root = useRef<T>(null)
  useEffect(() => {
    const controller = new AbortController()
    if (root.current) run(root.current, controller.signal)
    return () => controller.abort()
  }, [run])
  return root
}

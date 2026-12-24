export const FRONTS = {
  tabs: { pick: 'a browser', title: 'Safari, Chrome, Arc, Firefox, Edge, Brave, Vivaldi', says: 'previous and next tab', steps: 7 },
  zoom: { pick: 'a design app', title: 'Figma, Preview, Sketch', says: 'zoom out and in', steps: 8 },
  seek: { pick: 'a film', title: 'IINA', says: 'back and forward', steps: 16 },
  backlight: { pick: 'anything else', title: 'Everywhere else', says: 'keyboard light', steps: 16 },
}
export type Job = keyof typeof FRONTS
export const JOBS = Object.keys(FRONTS) as Job[]

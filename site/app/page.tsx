import { Cards } from '../components/cards/Cards'
import { Corners } from '../components/corners/Corners'
import { Costs } from '../components/costs/Costs'
import { Ending } from '../components/Ending'
import { Film } from '../components/film/Film'
import { Follow } from '../components/follow/Follow'
import { Glyphs } from '../components/Glyphs'
import { Install } from '../components/install/Install'
import { Nav } from '../components/nav/Nav'
import { Questions } from '../components/questions/Questions'
import { Settings } from '../components/settings/Settings'
import { Snap } from '../components/snap/Snap'
import { Stage } from '../components/stage/Stage'
import { Statement } from '../components/statement/Statement'

export default function Home() {
  return (
    <>
      <Glyphs />
      <Nav />
      <main>
        <Stage />
        <Statement />
        <Follow />
        <Corners />
        <Snap />
        <Costs />
        <Film />
        <Cards />
        <Settings />
        <Install />
        <Questions />
      </main>
      <Ending />
    </>
  )
}

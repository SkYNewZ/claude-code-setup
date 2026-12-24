import type { EngineInterface, Register, ThemeSetArgs } from 'claude-code'

import { makeColors } from './make-colors.js'
import { SCENES } from './scenes'

type Palette = {
  label: string
  alt: string
  roles: Record<'accent' | 'danger' | 'success' | 'warning' | 'pro', string>
  light: [string, string, string, string, string, string]
  dark: [string, string, string, string, string, string, string]
}

const PALETTES = {
  plongee: {
    label: 'Plongée',
    alt: 'Sous l’eau : l’épave du Donator sur le sable à droite et des gorgones rouges et jaunes ; la nuit, un faisceau de phare éclaire l’épave',
    roles: { accent: '#0b7fa8', danger: '#c0283a', success: '#3f8556', warning: '#c79a14', pro: '#7a4fa6' },
    light: ['#e3edf2', '#ecf3f6', '#f6fafb', '#0f2430', '#344b58', '#4a6270'],
    dark: ['#06101a', '#0a1622', '#0f1c2a', '#142232', '#e2eef5', '#bccdd8', '#91a5b4'],
  },
  calanque: {
    label: 'Calanque',
    alt: 'Une calanque : falaise calcaire, pins parasols, voilier sur la mer, puis la lune et un phare la nuit',
    roles: { accent: '#0e7c8a', danger: '#c0442f', success: '#4f7d2f', warning: '#b27414', pro: '#6b4fa0' },
    light: ['#efe6d8', '#f6efe4', '#fcf8f2', '#1d2a31', '#43535c', '#5a6a73'],
    dark: ['#0a1424', '#0f1d31', '#14253b', '#192b43', '#e6eef6', '#c0cdd9', '#95a6b6'],
  },
  foret: {
    label: 'Forêt',
    alt: 'Une vallée de sapins dans la brume au lever du soleil, puis sous les étoiles avec une cabane éclairée',
    roles: { accent: '#2e7d6b', danger: '#b6402f', success: '#4c8a2e', warning: '#b07a18', pro: '#6e55a3' },
    light: ['#ebe7df', '#f3f0ea', '#faf8f4', '#1b2620', '#3d4c43', '#55655b'],
    dark: ['#0a1214', '#0f191b', '#142123', '#19282a', '#e3eeea', '#bed0c9', '#93a89f'],
  },
  lac: {
    label: 'Lac de montagne',
    alt: 'Des sommets enneigés qui se reflètent dans un lac, puis la voie lactée et la lune',
    roles: { accent: '#2f62b5', danger: '#b8433a', success: '#3f8556', warning: '#ad7a1a', pro: '#6a55ad' },
    light: ['#e5ecf2', '#edf2f7', '#f7f9fc', '#162232', '#39485a', '#506074'],
    dark: ['#080e1c', '#0d1527', '#121c31', '#17223a', '#e5ebf6', '#bfcadc', '#94a1b8'],
  },
  village: {
    label: 'Village provençal',
    alt: 'Un village perché au-dessus des champs de lavande, puis ses fenêtres allumées sous les étoiles',
    roles: { accent: '#7a4fa6', danger: '#b8402c', success: '#5a7d2e', warning: '#b37516', pro: '#3f63b0' },
    light: ['#f0e7da', '#f7efe4', '#fcf8f1', '#2e2219', '#5a4636', '#705a48'],
    dark: ['#120f1d', '#191524', '#201b2d', '#262035', '#f1e9e1', '#d2c5ba', '#aa9d92'],
  },
} satisfies Record<string, Palette>
type Id = keyof typeof PALETTES
const IDS = Object.keys(PALETTES) as Id[]
const isId = (x: unknown): x is Id => typeof x === 'string' && x in PALETTES
const DEFAULT: Id = 'plongee'

const looks = {} as Record<Id, { look: ThemeSetArgs; problems: string[] }>
for (const id of IDS) {
  const p: Palette = PALETTES[id]
  const [l0, l1, l2, lt, ls, lm] = p.light
  const [d0, d1, d2, d3, dt, ds, dm] = p.dark
  const { theme, problems } = makeColors({
    label: p.label,
    roles: p.roles,
    light: { gray: { anchors: { 'surface-0': l0, 'surface-1': l1, 'surface-2': l2, 'text-primary': lt, 'text-secondary': ls, 'text-muted': lm } } },
    dark: { gray: { anchors: { 'surface-0': d0, 'surface-1': d1, 'surface-2': d2, 'surface-3': d3, 'text-primary': dt, 'text-secondary': ds, 'text-muted': dm } } },
  })
  // blur 0: frosting panels over a moving scene costs GPU on every frame
  looks[id] = { look: { colors: theme, backdrop: { scene: id, glass: { blur: 0, opacity: 0.82 } } }, problems }
}

async function apply($: EngineInterface, id: Id) {
  const bad = looks[id].problems.find(line => line.startsWith("Desktop won't paint"))
  if (bad !== undefined) $.ui.toast(bad)
  const set = await $.theme.set(looks[id].look)
  if (!set.isDrawn) $.ui.status(set.reason)
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({ name: 'jour-nuit', description: `Choisir le décor : ${IDS.join(', ')}` })
    const saved = await $.store.get('design')
    await apply($, isId(saved) ? saved : DEFAULT)
    return next(e)
  })

  on('command.run', { command: 'jour-nuit' }, async ($, e) => {
    const id = e.args.trim().toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '')
    if (!isId(id)) {
      return { text: `Décors : ${IDS.map(i => `${i} (${PALETTES[i].label})`).join(', ')}. Exemple : /jour-nuit foret` }
    }
    await $.store.set('design', id)
    await apply($, id)
    return { text: `Décor « ${PALETTES[id].label} » appliqué. Il suit le mode clair (jour) / sombre (nuit) de l’app.` }
  })

  on('ui.render', { component: 'Backdrop' }, ($, e, next) => {
    const id = e.props.scene
    if ((e.surface !== 'desktop' && e.surface !== 'mobile') || !isId(id)) return next(e)
    const { Svg } = $.ui.resolve(e)
    return <Svg source={SCENES[id]} alt={PALETTES[id].alt} />
  })
}

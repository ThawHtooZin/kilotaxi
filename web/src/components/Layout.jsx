import { useEffect, useState } from 'react'
import { Banknote, CarFront, ChevronRight, CircleHelp, LayoutDashboard, MapPinned, LogOut, Menu, MoreHorizontal, Phone, Route, Settings, ShieldCheck, X } from 'lucide-react'
import { useFleet } from '../lib/FleetContext'

export const navigation = [
  { id: 'overview', label: 'Overview', icon: LayoutDashboard },
  { id: 'live-map', label: 'Live Map', icon: MapPinned },
  { id: 'trips', label: 'Trips', icon: Route },
  { id: 'drivers', label: 'Drivers', icon: CarFront },
  { id: 'fares', label: 'Fare settings', icon: Banknote },
  { id: 'hotline', label: 'Taxi hotline', icon: Phone },
  { id: 'tools', label: 'Driver tools', icon: Settings },
  { id: 'admins', label: 'Admin accounts', icon: ShieldCheck },
]

export function TaxiMark({ size = 25 }) {
  return <svg width={size} height={size} viewBox="0 0 32 32" fill="none" aria-hidden="true">
    <path d="M7 14.5 9.6 8.8A3 3 0 0 1 12.4 7h7.2a3 3 0 0 1 2.8 1.8l2.6 5.7 1.5 1.7v7.3h-3.7v-2.2H9.2v2.2H5.5v-7.3L7 14.5Z" stroke="currentColor" strokeWidth="2" strokeLinejoin="round" />
    <path d="M8 14.5h16M9 18h2.5M20.5 18H23M13 7V5h6v2" stroke="currentColor" strokeWidth="2" strokeLinecap="round" />
  </svg>
}

export default function Layout({ page, children }) {
  const { session, logout } = useFleet()
  const [menuOpen, setMenuOpen] = useState(false)
  useEffect(() => {
    if (!menuOpen) return
    const closeOnEscape = (event) => { if (event.key === 'Escape') setMenuOpen(false) }
    window.addEventListener('keydown', closeOnEscape)
    return () => window.removeEventListener('keydown', closeOnEscape)
  }, [menuOpen])
  const current = navigation.find((item) => item.id === page) || navigation[0]
  const initials = session?.name?.split(' ').map((word) => word[0]).slice(0, 2).join('').toUpperCase()
  const date = new Intl.DateTimeFormat('en', { timeZone: 'Asia/Yangon', weekday: 'short', month: 'short', day: 'numeric' }).format(new Date())

  async function signOut() {
    try { await logout() } catch { /* Local session is cleared even if the API is unavailable. */ }
  }

  return <div className="min-h-screen bg-paper md:grid md:grid-cols-[72px_minmax(0,1fr)] lg:grid-cols-[252px_minmax(0,1fr)]">
    {menuOpen && <button aria-label="Close navigation" onClick={() => setMenuOpen(false)} className="fixed inset-0 z-30 bg-black/45 md:hidden" />}
    <aside className={'fixed inset-y-0 left-0 z-40 flex w-[min(280px,85vw)] flex-col overflow-y-auto bg-ink px-4 py-6 text-white transition-transform md:sticky md:top-0 md:h-dvh md:w-[72px] md:translate-x-0 md:px-2 lg:w-[252px] lg:px-4 ' + (menuOpen ? 'visible translate-x-0' : 'invisible -translate-x-full md:visible')}>
      <a href="#overview" onClick={() => setMenuOpen(false)} aria-label="Kilo Taxi overview" className="flex items-center gap-3 border-b border-white/10 px-2 pb-6 md:justify-center md:px-0 lg:justify-start lg:px-2">
        <span className="grid size-11 shrink-0 place-items-center rounded-xl bg-forest text-white"><TaxiMark size={29} /></span>
        <span className="md:hidden lg:block"><span className="block text-lg font-bold leading-tight tracking-tight">Kilo Taxi</span><span className="mt-0.5 block text-xs text-zinc-400">Fleet administration</span></span>
      </a>
      <div className="mt-7 px-3 md:hidden lg:block text-[10px] font-bold tracking-[0.18em] text-zinc-500">WORKSPACE</div>
      <nav aria-label="Administration" className="mt-3 grid gap-1 md:mt-6 lg:mt-3">
        {navigation.map(({ id, label, icon: Icon }, index) => <a key={id} href={'#' + id} aria-current={page === id ? 'page' : undefined}
          aria-label={label} title={label} onClick={() => setMenuOpen(false)} className={'nav-link md:justify-center md:px-0 lg:justify-start lg:px-3 ' + (page === id ? 'active' : '') + (index === 1 ? ' mt-1' : '')}>
          <Icon size={19} strokeWidth={1.8} /><span className="md:hidden lg:inline">{label}</span>
          {page === id && <ChevronRight size={15} className="ml-auto opacity-70 md:hidden lg:block" />}
        </a>)}
      </nav>
      <div className="mt-auto border-t border-white/10 px-2 pt-5 md:hidden lg:block">
        <div className="flex items-center gap-3 rounded-lg bg-white/5 p-3">
          <span className="grid size-9 place-items-center rounded-lg bg-forest/30 text-emerald-200"><CircleHelp size={18} /></span>
          <div><div className="text-sm font-semibold">Kilo Taxi Admin</div><div className="text-xs text-zinc-400">Operations workspace</div></div>
        </div>
      </div>
      <button aria-label="Close navigation" onClick={() => setMenuOpen(false)} className="absolute right-3 top-3 rounded p-1 text-zinc-400 md:hidden"><X size={18} /></button>
    </aside>
    <main className="min-w-0">
      <header className="sticky top-0 z-20 flex min-h-[60px] items-center sm:min-h-[72px] justify-between gap-3 border-b border-rule bg-paper/95 px-4 backdrop-blur sm:px-8 xl:px-10">
        <div className="flex min-w-0 items-center gap-3 text-sm">
          <button onClick={() => setMenuOpen(true)} aria-label="Open navigation" className="rounded-lg border border-rule bg-surface p-2 md:hidden"><Menu size={19} /></button>
          <span className="hidden text-muted sm:inline">Administration</span><ChevronRight size={15} className="hidden text-muted sm:block" />
          <span className="truncate font-semibold">{current.label}</span>
        </div>
        <div className="flex shrink-0 items-center gap-3">
          <span className="hidden text-xs font-medium text-muted md:inline">{date}</span>
          <span className="hidden h-6 w-px bg-rule md:inline" />
          <span className="grid size-9 place-items-center rounded-full bg-forest text-xs font-bold text-white">{initials || 'AD'}</span>
          <span className="hidden max-w-36 truncate text-sm font-semibold sm:inline">{session.name}</span>
          <button className="rounded-lg p-2 text-muted hover:bg-surface" aria-label="Sign out" onClick={signOut}><LogOut size={18} /></button>
        </div>
      </header>
      <div className="mx-auto max-w-[1600px] px-4 py-5 pb-28 sm:px-6 md:px-6 md:py-7 lg:px-8 xl:px-10 xl:py-9">
        {children}
      </div>
    </main>
    <nav aria-label="Quick navigation" className="mobile-nav md:hidden">
      {navigation.filter((item) => ['overview', 'trips', 'drivers'].includes(item.id)).map(({ id, label, icon: Icon }) => <a key={id} href={'#' + id}
        aria-current={page === id ? 'page' : undefined} className={page === id ? 'selected' : ''}>
        <Icon size={21} /><span>{label}</span>
      </a>)}
      <button type="button" onClick={() => setMenuOpen(true)} aria-label="More navigation" aria-expanded={menuOpen}
        className={!['overview', 'trips', 'drivers'].includes(page) ? 'selected' : ''}>
        <MoreHorizontal size={22} /><span>More</span>
      </button>
    </nav>
  </div>
}

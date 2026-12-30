import { useEffect, useState } from 'react'
import { ArrowRight, LockKeyhole } from 'lucide-react'
import Layout, { navigation, TaxiMark } from './components/Layout'
import { Notice } from './components/PageParts'
import { FleetProvider, useFleet } from './lib/FleetContext'
import Overview from './pages/Overview'
import LiveMap from './pages/LiveMap'
import Trips from './pages/Trips'
import Drivers from './pages/Drivers'
import Fares from './pages/Fares'
import Hotline from './pages/Hotline'
import FleetTools from './pages/FleetTools'
import AdminAccounts from './pages/AdminAccounts'

function currentPage() {
  const page = window.location.hash.slice(1)
  return navigation.some((item) => item.id === page) ? page : 'overview'
}

function LoginPage() {
  const { login, authMessage } = useFleet()
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)

  async function submit(event) {
    event.preventDefault()
    if (busy) return
    setBusy(true)
    setError('')
    try { await login(email, password) }
    catch (failure) { setError(failure.message || 'Could not sign in. Check the API connection.') }
    finally { setBusy(false) }
  }

  return <main className="grid min-h-screen place-items-center bg-paper px-5 py-10">
    <div className="w-full max-w-[420px]">
      <div className="mb-7 flex items-center gap-3">
        <span className="grid size-12 place-items-center rounded-xl bg-forest text-white"><TaxiMark size={30} /></span>
        <div><p className="text-xl font-bold tracking-tight">Kilo Taxi</p>
          <p className="text-sm text-muted">Fleet administration</p></div>
      </div>
      <section className="panel p-6 sm:p-8" aria-labelledby="login-title">
        <span className="mb-5 grid size-11 place-items-center rounded-xl bg-pale text-forest"><LockKeyhole size={21} /></span>
        <h1 id="login-title" className="text-2xl font-bold tracking-tight">Admin sign in</h1>
        <p className="mt-1.5 text-sm text-muted">Sign in to access the fleet dashboard.</p>
        <form className="mt-6 grid gap-4" onSubmit={submit}>
          <label className="field-label">Email address<input className="field" type="email" autoComplete="username"
            required autoFocus value={email} onChange={(event) => setEmail(event.target.value)} /></label>
          <label className="field-label">Password<input className="field" type="password" autoComplete="current-password"
            required value={password} onChange={(event) => setPassword(event.target.value)} /></label>
          <div role="alert"><Notice error={error || authMessage} /></div>
          <button className="button-primary mt-1 min-h-11" disabled={busy}>
            {busy ? 'Signing in…' : 'Sign in'} <ArrowRight size={17} />
          </button>
        </form>
      </section>
    </div>
  </main>
}

function Workspace() {
  const [page, setPage] = useState(currentPage)
  const { session, checkingSession } = useFleet()
  useEffect(() => {
    const update = () => { setPage(currentPage()); window.scrollTo(0, 0) }
    window.addEventListener('hashchange', update)
    return () => window.removeEventListener('hashchange', update)
  }, [])
  if (checkingSession) return <main className="grid min-h-screen place-items-center text-sm text-muted" role="status">Verifying session…</main>
  if (!session) return <LoginPage />

  const pages = { 'live-map': LiveMap, overview: Overview, trips: Trips, drivers: Drivers, fares: Fares, hotline: Hotline, tools: FleetTools, admins: AdminAccounts }
  const Page = pages[page]
  return <Layout page={page}><Page /></Layout>
}

export default function App() {
  return <FleetProvider><Workspace /></FleetProvider>
}

import { useId, useState } from 'react'
import { Banknote, ChevronRight, CircleGauge, Route, UsersRound } from 'lucide-react'
import { useFleetResource } from '../lib/FleetContext'
import TripTable, { km, money } from '../components/TripTable'
import TripDetail from '../components/TripDetail'

function compact(value) {
  return new Intl.NumberFormat('en', { notation: 'compact', maximumFractionDigits: 1 }).format(value)
}

function dayLabel(date) {
  return new Intl.DateTimeFormat('en', { timeZone: 'UTC', weekday: 'short' }).format(new Date(date + 'T12:00:00Z'))
}

function RevenueChart({ daily }) {
  const gradient = 'revenue-' + useId().replace(/[^a-zA-Z0-9_-]/g, '')
  const maximum = Math.max(10000, Math.ceil(Math.max(0, ...daily.map((day) => day.total_mmk)) / 10000) * 10000)
  const width = 700
  const height = 180
  const points = daily.map((day, index) => ({
    x: daily.length === 1 ? width / 2 : (index / (daily.length - 1)) * width,
    y: height - (day.total_mmk / maximum) * height,
  }))
  const line = points.reduce((path, point, index) => {
    if (!index) return 'M ' + point.x + ' ' + point.y
    const previous = points[index - 1]
    const middle = (previous.x + point.x) / 2
    return path + ' C ' + middle + ' ' + previous.y + ', ' + middle + ' ' + point.y + ', ' + point.x + ' ' + point.y
  }, '')
  const area = points.length ? line + ' L ' + points.at(-1).x + ' ' + height + ' L ' + points[0].x + ' ' + height + ' Z' : ''

  return <div className="mt-7">
    <div className="flex gap-3">
      <div className="flex h-[190px] w-10 shrink-0 flex-col justify-between py-0.5 text-right text-[11px] font-medium text-muted">
        {[1, .75, .5, .25, 0].map((fraction) => <span key={fraction}>{compact(maximum * fraction)}</span>)}
      </div>
      <svg role="img" aria-label="Daily revenue chart" className="h-[190px] w-0 min-w-0 flex-1 overflow-hidden" viewBox="0 0 700 180" preserveAspectRatio="none">
        <defs><linearGradient id={gradient} x1="0" x2="0" y1="0" y2="1">
          <stop offset="0%" stopColor="#319267" stopOpacity=".24" /><stop offset="100%" stopColor="#319267" stopOpacity=".025" />
        </linearGradient></defs>
        {[0, 45, 90, 135, 180].map((y) => <line key={y} x1="0" x2="700" y1={y} y2={y} stroke="#dfe5df" strokeDasharray={y === 180 ? undefined : '4 5'} vectorEffect="non-scaling-stroke" />)}
        <path d={area} fill={'url(#' + gradient + ')'} />
        <path d={line} fill="none" stroke="#1d6647" strokeWidth="2.8" strokeLinecap="round" vectorEffect="non-scaling-stroke" />
        {points.map((point, index) => <circle key={daily[index].date} cx={point.x} cy={point.y} r={daily.length > 10 ? 2.5 : 4} fill="#fff" stroke="#1d6647" strokeWidth="2" vectorEffect="non-scaling-stroke">
          <title>{daily[index].date + ': ' + money(daily[index].total_mmk) + ' MMK'}</title>
        </circle>)}
      </svg>
    </div>
    <div className="ml-12 mt-3 flex justify-between text-[11px] font-medium text-muted">
      {daily.map((day, index) => <span key={day.date} className={daily.length > 10 && index % 5 !== 0 && index !== daily.length - 1 ? 'invisible w-0' : ''}>
        {daily.length > 10 ? Number(day.date.slice(-2)) : dayLabel(day.date)}
      </span>)}
    </div>
  </div>
}

function Metric({ icon: Icon, label, value, unit, caption }) {
  return <article className="panel min-w-0 p-3 sm:p-6">
    <div className="flex items-start justify-between gap-2">
      <p className="pt-1 text-sm font-semibold text-muted">{label}</p>
      <span className="grid size-9 shrink-0 place-items-center rounded-lg bg-pale text-forest"><Icon size={19} strokeWidth={1.8} /></span>
    </div>
    <div className="mt-4 flex flex-wrap items-baseline gap-x-1.5">
      <span className="text-[clamp(1.55rem,2.4vw,2.25rem)] font-semibold leading-none tracking-[-0.045em] text-ink">{value}</span>
      {unit && <span className="text-xs font-semibold text-muted">{unit}</span>}
    </div>
    <p className="mt-3 text-xs text-muted">{caption}</p>
  </article>
}

function FleetSnapshot({ active, total }) {
  const ratio = total ? Math.min(active / total, 1) : 0
  const circumference = 2 * Math.PI * 49
  return <section className="panel min-w-0 flex flex-col p-5 sm:p-6">
    <div>
      <p className="eyebrow">Driver activity</p>
      <h2 className="mt-1 text-xl font-semibold tracking-tight">Fleet snapshot</h2>
      <p className="mt-1 text-sm text-muted">Drivers in the selected period</p>
    </div>
    <div className="my-5 flex flex-1 items-center justify-center">
      <div className="relative size-36">
        <svg viewBox="0 0 120 120" className="size-full -rotate-90" aria-hidden="true">
          <circle cx="60" cy="60" r="49" fill="none" stroke="#e5ebe5" strokeWidth="11" />
          <circle cx="60" cy="60" r="49" fill="none" stroke="#1d6647" strokeWidth="11" strokeLinecap="round" strokeDasharray={circumference} strokeDashoffset={circumference * (1 - ratio)} opacity={ratio ? 1 : 0} />
        </svg>
        <div className="absolute inset-0 flex flex-col items-center justify-center">
          <span className="text-3xl font-semibold tracking-tight">{active}</span><span className="text-xs text-muted">Active</span>
        </div>
      </div>
    </div>
    <div className="grid gap-2 text-sm">
      <div className="flex justify-between"><span className="flex items-center gap-2 text-muted"><i className="size-2.5 rounded-full bg-forest" />With trips</span><strong>{active}</strong></div>
      <div className="flex justify-between"><span className="flex items-center gap-2 text-muted"><i className="size-2.5 rounded-full bg-[#dce5dc]" />Without trips</span><strong>{Math.max(0, total - active)}</strong></div>
    </div>
    <a href="#drivers" className="mt-5 flex items-center gap-1 border-t border-rule pt-4 text-sm font-semibold text-forest hover:text-forest-dark">Manage drivers <ChevronRight size={16} /></a>
  </section>
}

export default function Overview() {
  const [period, setPeriod] = useState(7)
  const [selected, setSelected] = useState(null)
  const { data, loading, error } = useFleetResource('/admin/overview?period=' + period)
  const totals = data?.totals

  return <>
    <div className="mb-7 flex flex-wrap items-end justify-between gap-4">
      <div>
        <p className="eyebrow">Fleet operations</p>
        <h1 className="mt-2 text-3xl font-semibold tracking-[-0.045em] sm:text-[40px] sm:leading-tight">Fleet overview</h1>
        <p className="mt-2 text-sm text-muted sm:text-base">Monitor completed trips, revenue and driver activity.</p>
      </div>
      <div className="flex rounded-lg border border-rule bg-surface p-1" aria-label="Reporting period">
        {[7, 30].map((days) => <button key={days} onClick={() => setPeriod(days)} aria-pressed={period === days}
          className={'rounded-md px-3 py-2 text-xs font-semibold transition-colors ' + (period === days ? 'bg-forest text-white' : 'text-muted hover:bg-paper')}>Last {days} days</button>)}
      </div>
    </div>
    {error && <p role="alert" className="mb-5 rounded-lg bg-red-50 p-4 text-sm text-red-800">{error}</p>}
    {!totals && loading && <p className="text-muted">Loading fleet activity…</p>}
    {totals && <>
      <div className="grid grid-cols-2 gap-3 sm:gap-4 lg:grid-cols-4">
        <Metric icon={Banknote} label="Total revenue" value={money(totals.revenue_mmk)} unit="MMK" caption={'Last ' + period + ' days'} />
        <Metric icon={CircleGauge} label="Completed trips" value={money(totals.trip_count)} caption="Submitted journeys" />
        <Metric icon={UsersRound} label="Active drivers" value={money(totals.active_drivers)} caption="Drivers with completed trips" />
        <Metric icon={Route} label="Distance traveled" value={km(totals.distance_m)} unit="km" caption="Across completed trips" />
      </div>
      <div className="mt-5 grid min-w-0 grid-cols-1 gap-5 lg:grid-cols-[minmax(0,2fr)_minmax(230px,0.8fr)]">
        <section className="panel min-w-0 p-5 sm:p-6">
          <div className="flex items-start justify-between gap-4">
            <div><p className="eyebrow">Revenue</p><h2 className="mt-1 text-xl font-semibold tracking-tight">Revenue over time</h2>
              <p className="mt-1 text-sm text-muted">Daily completed trip fares in MMK</p></div>
            <span className="mt-1 grid size-9 place-items-center rounded-lg border border-rule bg-paper text-forest"><Banknote size={18} /></span>
          </div>
          <RevenueChart daily={data.daily || []} />
        </section>
        <FleetSnapshot active={totals.active_drivers} total={totals.driver_count} />
      </div>
      <section className="panel mt-5 overflow-hidden">
        <div className="flex flex-wrap items-center justify-between gap-3 px-5 py-5 sm:px-6">
          <div><p className="eyebrow">Journey records</p><h2 className="mt-1 text-xl font-semibold tracking-tight">Recent trips</h2></div>
          <a href="#trips" className="button">View all trips <ChevronRight size={16} /></a>
        </div>
        <TripTable trips={data.recent_trips} onSelect={setSelected} />
      </section>
    </>}
    {selected && <TripDetail trip={selected} onClose={() => setSelected(null)} />}
  </>
}

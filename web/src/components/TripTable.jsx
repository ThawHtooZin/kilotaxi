import { ArrowUpRight } from 'lucide-react'

export const money = (amount) => new Intl.NumberFormat('en-US').format(Number(amount) || 0)
export const km = (metres) => ((Number(metres) || 0) / 1000).toLocaleString('en-US', { maximumFractionDigits: 1 })
export const dateTime = (date) => new Intl.DateTimeFormat('en', { timeZone: 'Asia/Yangon', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }).format(new Date(date))
export const initials = (name = '') => name.split(' ').filter(Boolean).map((part) => part[0]).slice(0, 2).join('').toUpperCase()

export default function TripTable({ trips, onSelect }) {
  if (!trips?.length) return <div className="px-6 py-12 text-center text-sm text-muted">No trips in this period.</div>
  return <div className="overflow-x-auto">
    <table className="data-table">
      <thead><tr><th>Driver</th><th>Vehicle</th><th>Ended</th><th>Distance</th><th>Fare</th><th>Status</th><th><span className="sr-only">Details</span></th></tr></thead>
      <tbody>{trips.map((trip) => <tr key={trip.id}>
        <td><div className="flex items-center gap-3">
          <span className="grid size-9 shrink-0 place-items-center rounded-full bg-pale text-xs font-bold text-forest-dark">{initials(trip.driver?.name || trip.driver_name)}</span>
          <span className="font-semibold">{trip.driver?.name || trip.driver_name || 'Driver'}</span>
        </div></td>
        <td className="text-muted">{trip.driver?.registration || trip.driver_registration || '—'}</td>
        <td className="text-muted">{dateTime(trip.ended_at)}</td>
        <td>{km(trip.distance_m)} km</td>
        <td className="font-semibold">{trip.status === 'cancelled' ? '—' : <>{money(trip.total_mmk)} <span className="text-xs text-muted">MMK</span></>}</td>
        <td><span className={trip.status === 'cancelled' ? 'rounded-full bg-red-50 px-2.5 py-1 text-xs font-semibold text-red-700' : 'status-pill'}>{trip.status === 'cancelled' ? 'Cancelled' : 'Completed'}</span></td>
        <td><button onClick={() => onSelect(trip)} aria-label={'View trip for ' + (trip.driver?.name || trip.driver_name || 'driver')} className="rounded-md p-1.5 text-muted hover:bg-paper hover:text-forest"><ArrowUpRight size={17} /></button></td>
      </tr>)}</tbody>
    </table>
  </div>
}

import { ArrowUpRight, Trash2 } from 'lucide-react'
import DriverPhoto from './DriverPhoto'

export const money = (amount) => new Intl.NumberFormat('en-US').format(Number(amount) || 0)
export const km = (metres) => ((Number(metres) || 0) / 1000).toLocaleString('en-US', { maximumFractionDigits: 1 })
export const dateTime = (date) => new Intl.DateTimeFormat('en', { timeZone: 'Asia/Yangon', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' }).format(new Date(date))
export const initials = (name = '') => name.split(' ').filter(Boolean).map((part) => part[0]).slice(0, 2).join('').toUpperCase()

export default function TripTable({ trips, onSelect, selection, onDelete }) {
  if (!trips?.length) return <div className="px-6 py-12 text-center text-sm text-muted">No trips in this period.</div>
  return <div className="responsive-table">
    <table className="data-table">
      <thead><tr><th>Driver</th><th>Vehicle</th><th>Ended</th><th>Distance</th><th>Fare</th><th>Status</th><th><span className="sr-only">Details</span></th></tr></thead>
      <tbody>{trips.map((trip) => <tr key={trip.id}>
        <td data-label="Driver"><div className="flex items-center gap-3">
          {selection && <label className="flex size-8 shrink-0 items-center justify-center">
            <input type="checkbox" className="size-4 accent-forest" aria-label={'Select trip ' + trip.id}
              checked={selection.contains(trip.id)} disabled={selection.disabled} onChange={() => selection.toggle(trip.id)} />
          </label>}
          <DriverPhoto driver={trip.driver} className="size-9" />
          <span className="font-semibold">{trip.driver?.name || trip.driver_name || 'Driver'}</span>
        </div></td>
        <td data-label="Vehicle" className="text-muted">{trip.driver?.registration || trip.driver_registration || '—'}</td>
        <td data-label="Ended" className="text-muted">{dateTime(trip.ended_at)}</td>
        <td data-label="Distance">{km(trip.distance_m)} km</td>
        <td data-label="Fare" className="font-semibold">{trip.status === 'cancelled' ? '—' : <span>{money(trip.total_mmk)} <span className="text-xs text-muted">MMK</span></span>}</td>
        <td data-label="Status"><span className={trip.status === 'cancelled' ? 'rounded-full bg-red-50 px-2.5 py-1 text-xs font-semibold text-red-700' : 'status-pill'}>{trip.status === 'cancelled' ? 'Cancelled' : 'Completed'}</span></td>
        <td data-label=""><div className="flex justify-end gap-2">
          <button onClick={() => onSelect(trip)} aria-label={'View trip for ' + (trip.driver?.name || trip.driver_name || 'driver')} className="trip-detail-button rounded-md p-1.5 text-muted hover:bg-paper hover:text-forest"><span className="hidden max-lg:inline">View details</span><ArrowUpRight size={17} /></button>
          {onDelete && <button type="button" className="button !text-red-700" aria-label={'Delete trip ' + trip.id} onClick={() => onDelete(trip)}><Trash2 size={16} /></button>}
        </div></td>
      </tr>)}</tbody>
    </table>
  </div>
}

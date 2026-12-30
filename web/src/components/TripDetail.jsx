import Modal from './Modal'
import { dateTime, km, money } from './TripTable'
import RouteMap from './RouteMap'
import DriverPhoto from './DriverPhoto'
import { useFleetResource } from '../lib/FleetContext'

export default function TripDetail({ trip, onClose }) {
  const route = useFleetResource('/admin/trips/' + trip.id + '/route')
  const rows = [
    ['Status', trip.status === 'cancelled' ? 'Cancelled' : 'Completed'],
    ['Vehicle', trip.driver?.registration || trip.driver_registration || '—'],
    ['Started', dateTime(trip.started_at)], ['Ended', dateTime(trip.ended_at)],
    ['Distance', km(trip.distance_m) + ' km'], ['Active time', Math.round(trip.active_seconds / 60) + ' min'],
    ['Waiting time', Math.round(trip.waiting_seconds / 60) + ' min'],
    ['Fare preset', trip.fare_snapshot?.name || '—'],
    ...(trip.status === 'cancelled' ? [] : [
    ['Base fare', money(trip.breakdown?.base_mmk) + ' MMK'],
    ['Distance charge', money(trip.breakdown?.distance_mmk) + ' MMK'],
    ['Waiting charge', money(trip.breakdown?.waiting_mmk) + ' MMK'],
    ['Extra charges', money(trip.breakdown?.extras_mmk) + ' MMK'],
    ...(trip.breakdown?.time_mmk ? [['Time charges', money(trip.breakdown.time_mmk) + ' MMK']] : []),
      ...(trip.extras || []).map((extra) => [extra.label, money(extra.amount) + ' MMK']),
    ]),
  ]
  return <Modal title="Trip details" subtitle={trip.status === 'cancelled' ? 'Cancelled journey' : 'Submitted journey record'} onClose={onClose} wide>
    <div className="mb-5 flex items-center gap-3 rounded-xl border border-rule bg-paper p-3">
      <DriverPhoto driver={trip.driver} className="size-14" />
      <div><p className="text-xs text-muted">Driver</p>
        <p className="font-semibold">{trip.driver?.name || trip.driver_name || 'Unknown driver'}</p></div>
    </div>
    <section className="mb-5">
      <h3 className="mb-2 font-semibold">Recorded route</h3>
      {route.loading ? <p className="text-sm text-muted">Loading route…</p>
        : route.error ? <p className="text-sm text-muted">{route.error}</p>
        : route.data && <>
          <RouteMap segments={route.data.segments || []} gpsSamples={route.data.gps_samples} mode={route.data.mode} chargeEvents={route.data.charge_events || []} />
          <p className="mt-2 text-xs text-muted">{route.data.mode === 'road'
            ? 'GPS matched to the road network.'
            : 'Showing recorded GPS points. Road matching is unavailable for this trip.'}</p>
        </>}
    </section>
    <dl className="grid gap-3">{rows.map(([label, value]) => <div className="flex justify-between gap-4 border-b border-rule/70 pb-2 text-sm" key={label}><dt className="text-muted">{label}</dt><dd className="text-right font-medium">{value}</dd></div>)}</dl>
    {trip.status !== 'cancelled' && <div className="mt-4 flex items-center justify-between rounded-lg bg-pale p-4 text-forest-dark"><span className="font-semibold">Total fare</span><strong>{money(trip.total_mmk)} MMK</strong></div>}
  </Modal>
}

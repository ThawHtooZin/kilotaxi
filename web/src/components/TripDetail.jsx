import Modal from './Modal'
import { dateTime, km, money } from './TripTable'

export default function TripDetail({ trip, onClose }) {
  const rows = [
    ['Driver', trip.driver?.name || '—'], ['Vehicle', trip.driver?.registration || '—'],
    ['Started', dateTime(trip.started_at)], ['Completed', dateTime(trip.ended_at)],
    ['Distance', km(trip.distance_m) + ' km'], ['Active time', Math.round(trip.active_seconds / 60) + ' min'],
    ['Waiting time', Math.round(trip.waiting_seconds / 60) + ' min'],
    ['Fare preset', trip.fare_snapshot?.name || '—'],
  ]
  return <Modal title="Trip details" subtitle="Submitted journey record" onClose={onClose}>
    <dl className="grid gap-3">{rows.map(([label, value]) => <div className="flex justify-between gap-4 border-b border-rule/70 pb-2 text-sm" key={label}><dt className="text-muted">{label}</dt><dd className="text-right font-medium">{value}</dd></div>)}</dl>
    <div className="mt-4 flex items-center justify-between rounded-lg bg-pale p-4 text-forest-dark"><span className="font-semibold">Total fare</span><strong>{money(trip.total_mmk)} MMK</strong></div>
  </Modal>
}

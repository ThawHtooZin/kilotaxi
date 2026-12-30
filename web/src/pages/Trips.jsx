import { useState } from 'react'
import { ChevronLeft, ChevronRight } from 'lucide-react'
import { useFleetResource } from '../lib/FleetContext'
import { Notice, PageHeading, SearchField } from '../components/PageParts'
import TripTable from '../components/TripTable'
import TripDetail from '../components/TripDetail'

export default function Trips() {
  const [search, setSearch] = useState('')
  const [page, setPage] = useState(1)
  const [status, setStatus] = useState('')
  const [from, setFrom] = useState('')
  const [to, setTo] = useState('')
  const [selected, setSelected] = useState(null)
  const { data, error, loading } = useFleetResource('/admin/trips?' + new URLSearchParams({ search, page, status, from, to }))
  return <>
    <PageHeading eyebrow="Journey records" title="Trips" description="Review completed and cancelled journeys submitted by drivers." />
    <section className="panel overflow-hidden">
      <div className="flex flex-wrap items-center justify-between gap-3 p-5 sm:px-6">
        <h2 className="text-xl font-semibold tracking-tight">Trip history</h2>
        <SearchField value={search} onChange={(value) => { setSearch(value); setPage(1) }} placeholder="Search driver or vehicle" />
      </div>
      <div className="trip-filters flex flex-wrap gap-3 px-5 pb-5 sm:px-6">
        <label className="field-label">Status<select className="field" value={status} onChange={e => { setStatus(e.target.value); setPage(1) }}>
          <option value="">All</option><option value="completed">Completed</option><option value="cancelled">Cancelled</option>
        </select></label>
        <label className="field-label">From<input className="field" type="date" value={from} onChange={e => { setFrom(e.target.value); setPage(1) }} /></label>
        <label className="field-label">To<input className="field" type="date" min={from || undefined} value={to} onChange={e => { setTo(e.target.value); setPage(1) }} /></label>
      </div>
      <Notice error={error} />
      {loading && !data ? <p className="p-6 text-muted">Loading trips…</p> : <TripTable trips={data?.data} onSelect={setSelected} />}
      {data && <div className="flex items-center justify-end gap-3 border-t border-rule p-4 text-sm text-muted">
        <button className="button" disabled={page <= 1} onClick={() => setPage(page - 1)}><ChevronLeft size={16} /> Previous</button>
        <span>{page} / {data.last_page}</span>
        <button className="button" disabled={page >= data.last_page} onClick={() => setPage(page + 1)}>Next <ChevronRight size={16} /></button>
      </div>}
    </section>
    {selected && <TripDetail trip={selected} onClose={() => setSelected(null)} />}
  </>
}

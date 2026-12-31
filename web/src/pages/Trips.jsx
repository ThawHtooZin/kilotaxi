import { useState } from 'react'
import { ChevronLeft, ChevronRight, Trash2 } from 'lucide-react'
import { useFleet, useFleetResource } from '../lib/FleetContext'
import { Notice, PageHeading, SearchField } from '../components/PageParts'
import Modal from '../components/Modal'
import TripTable from '../components/TripTable'
import TripDetail from '../components/TripDetail'

export default function Trips() {
  const { mutate, refresh } = useFleet()
  const [filters, setFilters] = useState({ search: '', status: '', from: '', to: '' })
  const [page, setPage] = useState(1)
  const [detail, setDetail] = useState(null)
  const [selectedIds, setSelectedIds] = useState(() => new Set())
  const [matching, setMatching] = useState(null)
  const [pending, setPending] = useState(null)
  const [deleting, setDeleting] = useState(false)
  const [deleteError, setDeleteError] = useState('')
  const [feedback, setFeedback] = useState('')
  const { data, error, loading } = useFleetResource('/admin/trips?' + new URLSearchParams({ ...filters, page }))
  const pageIds = (data?.data ?? []).map(trip => trip.id)
  const pageSelected = pageIds.length > 0 && pageIds.every(id => selectedIds.has(id))
  const selectedCount = matching?.expected_count ?? selectedIds.size
  const hasFilter = Object.values(filters).some(value => value.trim())

  function clearSelection() {
    setSelectedIds(new Set())
    setMatching(null)
  }

  function changeFilter(name, value) {
    setFilters({ ...filters, [name]: value })
    setPage(1)
    clearSelection()
    setFeedback('')
    setDeleteError('')
  }

  function toggleTrips(ids, select) {
    setSelectedIds(current => {
      const next = new Set(current)
      for (const id of ids) {
        if (select) next.add(id)
        else next.delete(id)
      }
      return next
    })
  }

  function confirmDelete(target) {
    setDeleteError('')
    setFeedback('')
    setPending(target)
  }

  async function deleteTrips() {
    if (deleting || !pending) return
    setDeleting(true)
    try {
      const result = pending.id
        ? await mutate('/admin/trips/' + pending.id, 'DELETE')
        : await mutate('/admin/trips/bulk-delete', 'POST', pending.body)
      setFeedback(result.deleted === 1 ? '1 trip deleted.' : result.deleted + ' trips deleted.')
      setPending(null)
      clearSelection()
      setPage(1)
    } catch (failure) {
      setDeleteError(failure.message)
      if (pending.body?.mode === 'filtered') {
        setPending(null)
        clearSelection()
        refresh()
      }
    } finally {
      setDeleting(false)
    }
  }

  return <>
    <PageHeading eyebrow="Journey records" title="Trips" description="Review completed and cancelled journeys submitted by drivers." />
    <section className="panel overflow-hidden">
      <div className="flex flex-wrap items-center justify-between gap-3 p-5 sm:px-6">
        <h2 className="text-xl font-semibold tracking-tight">Trip history</h2>
        <SearchField value={filters.search} onChange={value => changeFilter('search', value)} placeholder="Search driver or vehicle" />
      </div>
      <div className="trip-filters flex flex-wrap gap-3 px-5 pb-5 sm:px-6">
        <label className="field-label">Status<select className="field" value={filters.status} onChange={event => changeFilter('status', event.target.value)}>
          <option value="">All</option><option value="completed">Completed</option><option value="cancelled">Cancelled</option>
        </select></label>
        <label className="field-label">From<input className="field" type="date" value={filters.from} onChange={event => changeFilter('from', event.target.value)} /></label>
        <label className="field-label">To<input className="field" type="date" min={filters.from || undefined} value={filters.to} onChange={event => changeFilter('to', event.target.value)} /></label>
      </div>
      <div className="flex flex-wrap items-center gap-2 border-y border-rule px-5 py-3 sm:px-6">
        <label className="flex min-h-11 items-center gap-2 pr-2 text-sm">
          <input type="checkbox" className="size-4 accent-forest" checked={Boolean(matching) || pageSelected}
            disabled={!pageIds.length || Boolean(matching)} onChange={event => toggleTrips(pageIds, event.target.checked)}
            ref={input => { if (input) input.indeterminate = !matching && !pageSelected && pageIds.some(id => selectedIds.has(id)) }} />
          Select page
        </label>
        {hasFilter && data?.total > 0 && !matching && <button type="button" className="button" onClick={() => {
          setMatching({ ...filters, mode: 'filtered', expected_count: data.total, through_id: data.through_id })
          setSelectedIds(new Set())
        }}>Select all {data.total} matches</button>}
        {selectedCount > 0 && <>
          <span role="status" className="text-sm text-muted">{selectedCount} selected</span>
          <button type="button" className="button" onClick={clearSelection}>Clear selection</button>
          <button type="button" className="button !text-red-700" disabled={loading} onClick={() => confirmDelete({
            count: selectedCount,
            body: matching ?? { mode: 'selected', ids: [...selectedIds] },
          })}><Trash2 size={16} /> Delete selected</button>
        </>}
      </div>
      <Notice error={error || (!pending ? deleteError : '')} />
      {feedback && <p role="status" className="px-5 pt-4 text-sm text-forest">{feedback}</p>}
      {loading && !data ? <p className="p-6 text-muted">Loading trips…</p> : <TripTable
        trips={data?.data} onSelect={setDetail}
        selection={{ contains: id => Boolean(matching) || selectedIds.has(id), disabled: Boolean(matching), toggle: id => toggleTrips([id], !selectedIds.has(id)) }}
        onDelete={trip => confirmDelete({ id: trip.id, count: 1 })} />}
      {data && <div className="flex items-center justify-end gap-3 border-t border-rule p-4 text-sm text-muted">
        <button className="button" disabled={page <= 1} onClick={() => setPage(page - 1)}><ChevronLeft size={16} /> Previous</button>
        <span>{page} / {data.last_page}</span>
        <button className="button" disabled={page >= data.last_page} onClick={() => setPage(page + 1)}>Next <ChevronRight size={16} /></button>
      </div>}
    </section>
    {detail && <TripDetail trip={detail} onClose={() => setDetail(null)} />}
    {pending && <Modal title={pending.count === 1 ? 'Delete trip?' : 'Delete ' + pending.count + ' trips?'}
      subtitle="Deleted trips are removed from trip history and fleet reports. Wallet transactions are kept."
      onClose={() => { if (!deleting) setPending(null) }}>
      <Notice error={deleteError} />
      <div className="flex justify-end gap-2">
        <button type="button" className="button" disabled={deleting} onClick={() => setPending(null)}>Cancel</button>
        <button type="button" className="button !border-red-700 !bg-red-700 !text-white" disabled={deleting} onClick={deleteTrips}>
          {deleting ? 'Deleting…' : pending.count === 1 ? 'Delete trip' : 'Delete trips'}
        </button>
      </div>
    </Modal>}
  </>
}

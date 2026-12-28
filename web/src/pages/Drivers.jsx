import { useEffect, useState } from 'react'
import { CarFront, Plus, Trash2 } from 'lucide-react'
import { useFleet, useFleetResource } from '../lib/FleetContext'
import { Notice, PageHeading, SearchField } from '../components/PageParts'
import Modal from '../components/Modal'
import { initials } from '../components/TripTable'
import { fetchDriverPhoto } from '../lib/api'

const emptyDriver = { name: '', phone: '', password: '', vehicle_model: '', registration: '', enabled: true }

function DriverPhoto({ driver, token, file, className = 'size-12', large = false }) {
  const [url, setUrl] = useState('')
  useEffect(() => {
    const abort = new AbortController()
    let objectUrl
    setUrl('')
    async function load() {
      try {
        const blob = file || (driver?.has_profile_photo && token
          ? await fetchDriverPhoto(driver.id, token, abort.signal) : null)
        if (!blob || abort.signal.aborted) return
        objectUrl = URL.createObjectURL(blob)
        setUrl(objectUrl)
      } catch { /* Keep the initials placeholder if unavailable. */ }
    }
    void load()
    return () => { abort.abort(); if (objectUrl) URL.revokeObjectURL(objectUrl) }
  }, [driver?.id, driver?.has_profile_photo, token, file])
  return url
    ? <img src={url} alt="Driver profile" className={className + ' shrink-0 rounded-xl ' + (large ? 'bg-paper object-contain' : 'object-cover')} />
    : <span className={className + ' grid shrink-0 place-items-center rounded-xl bg-pale text-xs font-bold text-forest-dark'}>{initials(driver?.name || 'Driver')}</span>
}

function ReviewRegistration({ driver, token, rejectFirst, onClose, onApprove, onReject }) {
  const [rejecting, setRejecting] = useState(rejectFirst)
  const [zoomed, setZoomed] = useState(false)
  const [reason, setReason] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  async function submit() {
    setBusy(true)
    setError('')
    try {
      if (rejecting) await onReject(driver, reason)
      else await onApprove(driver)
      onClose()
    } catch (failure) { setError(failure.message) } finally { setBusy(false) }
  }
  return <Modal title={rejecting ? 'Reject registration' : 'Review registration'}
    subtitle="Check the driver’s photo and details before deciding." onClose={onClose}>
    <div className="grid gap-4">
      <DriverPhoto driver={driver} token={token} className={zoomed ? 'h-[55vh] w-full' : 'h-56 w-full'} large />
      {driver.has_profile_photo && <button className="button justify-self-start" onClick={() => setZoomed(!zoomed)}>
        {zoomed ? 'Reduce photo' : 'Enlarge photo'}
      </button>}
      <div className="grid gap-2 text-sm">
        <p className="text-lg font-semibold">{driver.name}</p>
        <p>Phone · {driver.phone}</p>
        <p>Vehicle · {driver.vehicle_model || '—'}</p>
        <p>Registration · {driver.registration || '—'}</p>
      </div>
      {rejecting && <label className="field-label">Reason (optional)
        <textarea className="field mt-1" rows={3} maxLength={500} value={reason}
          onChange={(event) => setReason(event.target.value)} placeholder="Record why this registration was rejected" />
      </label>}
      <Notice error={error} />
      <div className="flex flex-wrap justify-end gap-2">
        {rejecting
          ? <button className="button" disabled={busy} onClick={() => setRejecting(false)}>Back to review</button>
          : <button className="button text-red-700" disabled={busy} onClick={() => setRejecting(true)}>Reject</button>}
        <button className={rejecting ? 'button bg-red-700 text-white' : 'button-primary'} disabled={busy} onClick={submit}>
          {busy ? 'Saving…' : rejecting ? 'Confirm rejection' : 'Approve driver'}
        </button>
      </div>
    </div>
  </Modal>
}

function DriverForm({ driver, token, onClose, onSave }) {
  const [form, setForm] = useState({ ...(driver || emptyDriver), password: '' })
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  const [photo, setPhoto] = useState(null)
  async function submit(event) {
    event.preventDefault()
    setBusy(true)
    setError('')
    try { await onSave(form, photo) } catch (failure) { setError(failure.message) } finally { setBusy(false) }
  }
  return <Modal title={driver ? 'Edit driver' : 'Add driver'} subtitle="Driver and vehicle details" onClose={onClose}>
    <form onSubmit={submit} className="grid gap-4">
      {driver?.registration_rejected_at && <p className="rounded-lg bg-red-50 p-3 text-sm text-red-800">
        Registration rejected{driver.registration_rejection_reason ? ' · ' + driver.registration_rejection_reason : ''}
      </p>}
      <div className="flex items-center gap-4">
        <DriverPhoto driver={driver} token={token} file={photo} className="size-16" />
        <label className="field-label">Profile photo
          <input type="file" accept="image/jpeg,image/png,image/webp" className="mt-1 block text-sm"
            onChange={(event) => setPhoto(event.target.files?.[0] || null)} />
        </label>
      </div>
      {[['name', 'Driver name'], ['phone', 'Phone number'], ['vehicle_model', 'Vehicle model'], ['registration', 'Registration']].map(([key, label]) =>
        <label className="field-label" key={key}>{label}{key !== 'phone' && ' (optional)'}<input className="field" value={form[key] || ''} required={key === 'phone'} maxLength={key === 'phone' || key === 'registration' ? 40 : 255}
          onChange={(event) => setForm({ ...form, [key]: event.target.value })} /></label>)}
      <label className="field-label">{driver?.has_password ? 'New password (leave blank to keep)' : 'Password'}
        <input className="field" type="password" autoComplete="new-password" value={form.password}
          required={!driver?.has_password} minLength={8} maxLength={128}
          onChange={(event) => setForm({ ...form, password: event.target.value })} /></label>
      {driver && <label className="flex items-center gap-2 text-sm font-medium"><input type="checkbox" checked={form.enabled} onChange={(event) => setForm({ ...form, enabled: event.target.checked })} className="accent-forest" /> Enabled</label>}
      <Notice error={error} />
      <div className="mt-2 flex justify-end gap-2"><button type="button" className="button" onClick={onClose}>Cancel</button><button className="button-primary" disabled={busy}>{busy ? 'Saving…' : 'Save driver'}</button></div>
    </form>
  </Modal>
}

export default function Drivers() {
  const { session, mutate } = useFleet()
  const [search, setSearch] = useState('')
  const [editing, setEditing] = useState(null)
  const [reviewing, setReviewing] = useState(null)
  const [actionError, setActionError] = useState('')
  const { data, error, loading } = useFleetResource('/admin/drivers?search=' + encodeURIComponent(search))

  function edit(driver) {
    if (!session) return
    setEditing(driver || 'new')
  }
  async function save(form, photo) {
    const creating = editing === 'new'
    const body = Object.fromEntries(['name', 'phone', 'vehicle_model', 'registration', 'enabled'].map((key) => [key, form[key]]))
    if (form.password) body.password = form.password
    const result = await mutate(creating ? '/admin/drivers' : '/admin/drivers/' + editing.id, creating ? 'POST' : 'PATCH', body)
    if (!result) return
    if (photo) {
      if (creating) setEditing(result)
      const upload = new FormData()
      upload.append('profile_photo', photo)
      await mutate('/admin/drivers/' + result.id + '/photo', 'POST', upload)
    }
    setEditing(null)
  }
  async function remove(driver) {
    if (!session) return
    if (!window.confirm('Delete this driver account? Completed trips will be retained.')) return
    try {
      await mutate('/admin/drivers/' + driver.id, 'DELETE')
      setActionError('')
    } catch (failure) { setActionError(failure.message) }
  }
  async function approve(driver) {
    await mutate('/admin/drivers/' + driver.id, 'PATCH', { enabled: true })
    setActionError('')
  }
  async function reject(driver, reason) {
    await mutate('/admin/drivers/' + driver.id + '/reject', 'POST', { reason: reason.trim() || null })
    setActionError('')
  }
  const pending = (data || []).filter((driver) => driver.registration_pending)

  return <>
    <PageHeading eyebrow="Fleet management" title="Drivers" description="Manage driver accounts and vehicles."
      action={<button className="button-primary" onClick={() => edit(null)}><Plus size={17} /> Add driver</button>} />
    {pending.length > 0 && <section className="panel mb-5 p-5">
      <h2 className="text-lg font-semibold">Registrations awaiting approval</h2>
      <p className="mt-1 text-sm text-muted">Review the driver details before approving access.</p>
      {pending.map((driver) => <div key={driver.id} className="mt-3 flex flex-wrap items-center gap-3 border-t border-rule pt-3">
        <DriverPhoto driver={driver} token={session?.token} />
        <div className="flex-1"><p className="font-semibold">{driver.name}</p>
          <p className="text-sm text-muted">{driver.phone}{driver.registration ? ' · ' + driver.registration : ''}{driver.vehicle_model ? ' · ' + driver.vehicle_model : ''}</p>
        </div>
        <button className="button" onClick={() => setReviewing({ driver, reject: false })}>Review</button>
        <button className="button text-red-700" onClick={() => setReviewing({ driver, reject: true })}>Reject</button>
        <button className="button-primary" onClick={() => approve(driver).catch((failure) => setActionError(failure.message))}>Approve</button>
      </div>)}
    </section>}
    <section className="panel overflow-hidden">
      <div className="flex flex-wrap items-center justify-between gap-3 p-5 sm:px-6"><h2 className="text-xl font-semibold tracking-tight">Driver directory</h2>
        <SearchField value={search} onChange={setSearch} placeholder="Search name, phone or registration" /></div>
      <Notice error={error || actionError} />
      {loading && !data ? <p className="p-6 text-muted">Loading drivers…</p> : !data?.length ? <p className="p-10 text-center text-muted">No drivers found.</p> :
        <div className="overflow-x-auto"><table className="data-table">
          <thead><tr><th>Driver</th><th>Vehicle</th><th>Registration</th><th>Status</th><th>Actions</th></tr></thead>
          <tbody>{data.map((driver) => <tr key={driver.id}>
            <td><div className="flex items-center gap-3"><DriverPhoto driver={driver} token={session?.token} className="size-9" /><div><span className="font-semibold">{driver.name}</span><p className="text-xs text-muted">{driver.phone}</p></div></div></td>
            <td className="text-muted"><span className="flex items-center gap-2"><CarFront size={16} />{driver.vehicle_model}</span></td>
            <td>{driver.registration}</td>
            <td><span className={driver.enabled ? 'status-pill' : 'rounded-full bg-zinc-100 px-2.5 py-1 text-xs font-semibold text-zinc-600'}>{driver.registration_pending ? 'Pending approval' : driver.registration_rejected_at ? 'Rejected' : driver.enabled ? 'Enabled' : 'Disabled'}</span></td>
            <td><div className="flex items-center gap-2"><button className="button" onClick={() => edit(driver)}>Edit</button>
              <button className="rounded-lg border border-rule p-2.5 text-muted hover:bg-paper" aria-label={'Delete ' + driver.name} onClick={() => remove(driver)}><Trash2 size={16} /></button></div></td>
          </tr>)}</tbody>
        </table></div>}
    </section>
    {editing && <DriverForm driver={editing === 'new' ? null : editing} token={session?.token} onClose={() => setEditing(null)} onSave={save} />}
    {reviewing && <ReviewRegistration driver={reviewing.driver} token={session?.token} rejectFirst={reviewing.reject}
      onClose={() => setReviewing(null)} onApprove={approve} onReject={reject} />}
  </>
}

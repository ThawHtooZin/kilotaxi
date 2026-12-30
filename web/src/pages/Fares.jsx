import { useState } from 'react'
import { Banknote, CirclePlus, Luggage, Moon, PawPrint, Pencil, Plane, Plus, Route, Star, Trash2, UsersRound, Waves } from 'lucide-react'
import { useFleet, useFleetResource } from '../lib/FleetContext'
import { Notice, PageHeading } from '../components/PageParts'
import Modal from '../components/Modal'
import { money } from '../components/TripTable'
import FareTimeRules from './FareTimeRules'

const fields = [
  ['name', 'Preset name'], ['base_fare', 'Base fare (MMK)'],
  ['per_km', 'Rate per km (MMK)'],
]
const empty = { name: '', area: 'city', base_fare: 1500, per_km: 700, waiting_free_minutes: 10, waiting_per_minute: 200, one_drop_mmk: 500 }
const icons = [
  ['plus', 'Extra', CirclePlus], ['passenger', 'Passenger', UsersRound], ['luggage', 'Luggage', Luggage],
  ['airport', 'Airport', Plane], ['pet', 'Pet', PawPrint], ['highway', 'Highway', Route],
  ['bridge', 'Bridge', Waves], ['night', 'Night', Moon], ['demand', 'Demand', Banknote],
]

function ChargeIcon({ name, size = 20 }) {
  const Icon = (icons.find(([key]) => key === name) || icons[0])[2]
  return <Icon size={size} aria-hidden="true" />
}

function FareForm({ fare, onClose, onSave }) {
  const [form, setForm] = useState(fare || empty)
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  async function submit(event) {
    event.preventDefault()
    setBusy(true)
    const body = Object.fromEntries(fields.map(([key]) => [key, key === 'name' ? form[key].trim() : Number(form[key])]))
    body.one_drop_mmk = Number(form.one_drop_mmk ?? 500)
    body.area = form.area || 'city'
    body.waiting_per_minute = Number(form.waiting_per_minute)
    body.waiting_free_minutes = Number(form.waiting_free_minutes)
    try { await onSave(body) } catch (failure) { setError(failure.message) } finally { setBusy(false) }
  }
  return <Modal title={fare ? 'Edit fare preset' : 'New fare preset'} subtitle="Set the rates used for future trips." onClose={onClose}>
    <form onSubmit={submit} className="grid grid-cols-1 gap-4 sm:grid-cols-2">
      <label className="field-label sm:col-span-2">Pricing area<select className="field" value={form.area || 'city'} onChange={(event) => setForm({ ...form, area: event.target.value })}>
        <option value="city">City</option><option value="outside">Outside city</option>
      </select></label>
      {fields.map(([key, label]) => <label key={key} className={'field-label ' + (key === 'name' ? 'sm:col-span-2' : '')}>{label}
        <input className="field" type={key === 'name' ? 'text' : 'number'} min={0} required
          value={form[key]} onChange={(event) => setForm({ ...form, [key]: event.target.value })} />
      </label>)}
      <label className="field-label sm:col-span-2">OneDrop price (MMK)
        <input className="field" type="number" min="0" max="10000000" required value={form.one_drop_mmk ?? 500}
          onChange={(event) => setForm({ ...form, one_drop_mmk: event.target.value })} />
      </label>
      <fieldset className="grid gap-3 rounded-xl border border-rule p-4 sm:col-span-2">
        <legend className="px-1 font-semibold">Waiting charges</legend>
        <div className="grid gap-3 sm:grid-cols-2">
          <label className="field-label">Free waiting time (minutes)
            <input className="field" type="number" min="0" max="1440" required value={form.waiting_free_minutes ?? ''} onChange={(event) => setForm({ ...form, waiting_free_minutes: event.target.value })} />
          </label>
          <label className="field-label">Charge per extra minute (MMK)
            <input className="field" type="number" min="0" max="1000000" required value={form.waiting_per_minute ?? ''} onChange={(event) => setForm({ ...form, waiting_per_minute: event.target.value })} />
          </label>
        </div>
        <p className="text-sm text-muted">The first set of minutes is free. Each additional completed minute is charged. Waiting adds up across the trip.</p>
      </fieldset>
      <div className="sm:col-span-2"><Notice error={error} /></div>
      <div className="flex justify-end gap-2 sm:col-span-2"><button type="button" className="button" onClick={onClose}>Cancel</button><button className="button-primary" disabled={busy}>Save preset</button></div>
    </form>
  </Modal>
}

function DeleteFareForm({ fare, fares, isDefault, onClose, onDelete }) {
  const alternatives = fares.filter((item) => item.id !== fare.id)
  const [replacement, setReplacement] = useState(alternatives[0]?.id || '')
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  async function submit(event) {
    event.preventDefault()
    setBusy(true)
    try { await onDelete(isDefault ? { default_fare_id: Number(replacement) } : undefined) }
    catch (failure) { setError(failure.message) } finally { setBusy(false) }
  }
  return <Modal title="Delete fare preset" subtitle={'Delete ' + fare.name + '?'} onClose={onClose}>
    <form className="grid gap-4" onSubmit={submit}>
      <p className="text-sm text-muted">Past trip records will retain their saved fare details.</p>
      {isDefault && <label className="field-label">New default fare
        <select className="field" required value={replacement} onChange={(e) => setReplacement(e.target.value)}>
          {alternatives.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
        </select>
      </label>}
      <Notice error={error} />
      <div className="flex justify-end gap-2"><button className="button" type="button" onClick={onClose}>Cancel</button>
        <button className="button-primary" disabled={busy || (isDefault && !replacement)}>{busy ? 'Deleting…' : 'Delete fare'}</button></div>
    </form>
  </Modal>
}

function ExtraChargeForm({ charge, onClose, onSave }) {
  const [form, setForm] = useState(charge || { label: '', amount: '', enabled: true, show_price: true, icon: 'plus' })
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  async function submit(event) {
    event.preventDefault()
    setBusy(true)
    try { await onSave({ label: form.label.trim(), amount: Number(form.amount), enabled: Boolean(Number(form.enabled)), show_price: Boolean(Number(form.show_price ?? true)), icon: form.icon || 'plus' }) }
    catch (failure) { setError(failure.message) } finally { setBusy(false) }
  }
  return <Modal title={charge ? 'Edit extra charge' : 'New extra charge'} subtitle="Drivers can select enabled charges during a trip." onClose={onClose}>
    <form className="grid gap-4" onSubmit={submit}>
      <label className="field-label">Label<input className="field" required maxLength={100} value={form.label}
        placeholder="+1 passenger" onChange={(event) => setForm({ ...form, label: event.target.value })} /></label>
      <label className="field-label">Amount (MMK)<input className="field" type="number" min="1" max="10000000" required
        value={form.amount} onChange={(event) => setForm({ ...form, amount: event.target.value })} /></label>
      <fieldset>
        <legend className="field-label mb-2">Icon</legend>
        <div className="grid grid-cols-3 gap-2 sm:grid-cols-5">
          {icons.map(([key, label]) => <button key={key} type="button" aria-pressed={(form.icon || 'plus') === key}
            onClick={() => setForm({ ...form, icon: key })}
            className={'flex min-h-18 flex-col items-center justify-center gap-1 rounded-xl border text-xs font-semibold ' +
              ((form.icon || 'plus') === key ? 'border-forest bg-pale text-forest-dark' : 'border-rule text-muted hover:bg-paper')}>
            <ChargeIcon name={key} size={24} />{label}
          </button>)}
        </div>
      </fieldset>
      <label className="flex items-center gap-2 text-sm font-medium"><input type="checkbox" checked={Boolean(form.enabled)}
        onChange={(event) => setForm({ ...form, enabled: event.target.checked })} className="accent-forest" /> Enabled</label>
      <label className="flex items-center gap-2 text-sm font-medium">
        <input type="checkbox" checked={Boolean(Number(form.show_price ?? true))}
          onChange={(event) => setForm({ ...form, show_price: event.target.checked })} className="accent-forest" />
        Show price to driver
      </label>
      <Notice error={error} />
      <div className="flex justify-end gap-2"><button className="button" type="button" onClick={onClose}>Cancel</button>
        <button className="button-primary" disabled={busy}>Save charge</button></div>
    </form>
  </Modal>
}

function ExtraCharges() {
  const { session, mutate } = useFleet()
  const { data, error } = useFleetResource('/admin/extra-charges')
  const [editing, setEditing] = useState(null)
  const [actionError, setActionError] = useState('')
  function edit(charge) {
    if (!session) return
    setEditing(charge || 'new')
  }
  async function save(body) {
    const creating = editing === 'new'
    await mutate(creating ? '/admin/extra-charges' : '/admin/extra-charges/' + editing.id, creating ? 'POST' : 'PATCH', body)
    setEditing(null)
  }
  async function remove(charge) {
    if (!session) return
    if (!window.confirm('Delete this extra charge?')) return
    try { await mutate('/admin/extra-charges/' + charge.id, 'DELETE'); setActionError('') }
    catch (failure) { setActionError(failure.message) }
  }
  return <section className="panel mt-5 p-6">
    <div className="flex flex-wrap items-center justify-between gap-3">
      <div><p className="eyebrow">Trip pricing</p><h2 className="mt-1 text-xl font-semibold">Extra charges</h2></div>
      <button className="button" onClick={() => edit(null)}><Plus size={16} /> Add charge</button>
    </div>
    <Notice error={error || actionError} />
    {!data?.length && <p className="mt-4 text-sm text-muted">No extra charges configured.</p>}
    {data?.map((charge) => <div key={charge.id} className="mt-3 flex items-center gap-3 border-t border-rule pt-3 text-sm">
      <span className="grid size-10 shrink-0 place-items-center rounded-xl bg-pale text-forest"><ChargeIcon name={charge.icon} /></span>
      <span className="flex-1 font-semibold">{charge.label} {!Number(charge.enabled) && '(Disabled)'}</span>
      <span>{money(charge.amount)} MMK</span>
      <button className="button" onClick={() => edit(charge)} aria-label={'Edit ' + charge.label}><Pencil size={15} /></button>
      <button className="button" onClick={() => remove(charge)} aria-label={'Delete ' + charge.label}><Trash2 size={15} /></button>
    </div>)}
    {editing && <ExtraChargeForm charge={editing === 'new' ? null : editing} onClose={() => setEditing(null)} onSave={save} />}
  </section>
}

export default function Fares() {
  const { session, mutate } = useFleet()
  const { data, error } = useFleetResource('/admin/fares')
  const settings = useFleetResource('/admin/settings')
  const [editing, setEditing] = useState(null)
  const [deleting, setDeleting] = useState(null)
  const [actionError, setActionError] = useState('')
  function edit(fare) {
    if (!session) return
    setEditing(fare || 'new')
  }
  async function save(body) {
    const creating = editing === 'new'
    await mutate(creating ? '/admin/fares' : '/admin/fares/' + editing.id, creating ? 'POST' : 'PATCH', body)
    setEditing(null)
  }
  async function setDefault(id) {
    if (!session) return
    if (!settings.data) return
    try {
      await mutate('/admin/settings', 'PATCH', { hotline: settings.data.hotline, default_fare_id: id })
      setActionError('')
    } catch (failure) { setActionError(failure.message) }
  }
  return <>
    <PageHeading eyebrow="Fleet management" title="Fare settings" description="Configure pricing presets for paired driver devices."
      action={<button className="button-primary" onClick={() => edit(null)}><Plus size={17} /> New preset</button>} />
    <Notice error={error || settings.error || actionError} />
    <div className="grid gap-4 xl:grid-cols-2">{data?.map((fare) => <article key={fare.id} className="panel p-6">
      <div className="flex items-start justify-between gap-3"><div><p className="eyebrow">{fare.area === 'outside' ? 'Outside city' : 'City'} fare</p><h2 className="mt-1 text-xl font-semibold">{fare.name}</h2></div>
        {settings.data?.default_fare_id === fare.id && <span className="status-pill"><Star size={13} /> Default</span>}</div>
      <dl className="mt-5 grid gap-3 text-sm">{[
        ['OneDrop', money(fare.one_drop_mmk ?? 500) + ' MMK'],
        ['Base fare', money(fare.base_fare) + ' MMK'],
        ['Distance rate', money(fare.per_km) + ' MMK / km'],
        ['Free waiting', fare.waiting_free_minutes + ' min'],
        ['Extra waiting charge', money(fare.waiting_per_minute) + ' MMK / min'],
      ].map(([label, value]) => <div key={label} className="flex justify-between gap-3 border-b border-rule/70 pb-2"><dt className="text-muted">{label}</dt><dd className="font-semibold">{value}</dd></div>)}</dl>
      <div className="mt-5 flex flex-wrap gap-2"><button className="button" onClick={() => edit(fare)}><Pencil size={15} /> Edit</button>
        <button className="button" disabled={!data || data.length <= 1 || !settings.data}
          title={data?.length <= 1 ? 'Keep at least one fare preset' : 'Delete fare preset'}
          onClick={() => setDeleting(fare)}><Trash2 size={15} /> Delete</button>
        {settings.data?.default_fare_id !== fare.id && <button className="button" onClick={() => setDefault(fare.id)}>Set default</button>}</div>
    </article>)}</div>
    <FareTimeRules />
    <ExtraCharges />
    {editing && <FareForm fare={editing === 'new' ? null : editing} onClose={() => setEditing(null)} onSave={save} />}
    {deleting && <DeleteFareForm fare={deleting} fares={data || []} isDefault={settings.data?.default_fare_id === deleting.id}
      onClose={() => setDeleting(null)} onDelete={async (body) => {
        await mutate('/admin/fares/' + deleting.id, 'DELETE', body)
        setDeleting(null)
      }} />}
  </>
}

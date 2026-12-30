import { useState } from 'react'
import { useFleet, useFleetResource } from '../lib/FleetContext'
import { Notice, PageHeading } from '../components/PageParts'
import DriverPhoto from '../components/DriverPhoto'
import { money, dateTime } from '../components/TripTable'

function Wallets() {
  const [driver, setDriver] = useState('')
  const { data, error } = useFleetResource('/admin/wallets' + (driver ? '?driver_id=' + driver : ''))
  const { mutate } = useFleet()
  const [amount, setAmount] = useState('')
  const [reason, setReason] = useState('')
  const [reference, setReference] = useState(() => crypto.randomUUID())
  const [failure, setFailure] = useState('')
  const [busy, setBusy] = useState(false)
  async function submit(event) {
    event.preventDefault()
    if (busy) return
    setBusy(true)
    try {
      await mutate('/admin/wallets', 'POST', { driver_id: Number(driver), amount: Number(amount), reason: reason.trim(), reference })
      setAmount(''); setReason(''); setReference(crypto.randomUUID()); setFailure('')
    } catch (e) { setFailure(e.message) } finally { setBusy(false) }
  }
  return <section className="panel grid gap-5 p-6">
    <h2 className="text-xl font-semibold">Driver wallets</h2>
    <p className="text-sm text-muted">Record credits with a positive amount and debits with a negative amount.</p>
    <Notice error={error || failure} />
    <form onSubmit={submit} className="grid gap-4 sm:grid-cols-2">
      <label className="field-label">Driver<select className="field" required value={driver} onChange={e => setDriver(e.target.value)}>
        <option value="">Select driver</option>{data?.drivers.map(d => <option key={d.id} value={d.id}>{d.name} · {money(d.balance)} MMK</option>)}
      </select></label>
      <label className="field-label">Amount (MMK)<input className="field" type="number" min="-100000000" max="100000000" required value={amount} onChange={e => setAmount(e.target.value)} /></label>
      <label className="field-label sm:col-span-2">Reason<input className="field" required maxLength={255} value={reason} onChange={e => setReason(e.target.value)} /></label>
      <button className="button-primary" disabled={busy || !driver}>Record adjustment</button>
    </form>
    <div className="responsive-table"><table className="data-table"><thead><tr><th>Date</th><th>Driver</th><th>Reason</th><th>Amount</th></tr></thead>
      <tbody>{data?.entries.map(e => <tr key={e.id}><td data-label="Date">{dateTime(e.created_at)}</td><td data-label="Driver"><div className="flex items-center gap-2">
          <DriverPhoto driver={data.drivers.find(d => d.id === e.driver_id)} className="size-8" />
          {data.drivers.find(d => d.id === e.driver_id)?.name || e.driver_name || (e.driver_id ? '#' + e.driver_id : 'Deleted driver')}
        </div></td>
        <td data-label="Reason">{e.reason}</td><td data-label="Amount">{money(e.amount)} MMK</td></tr>)}</tbody></table></div>
    {!data?.entries.length && <p className="text-sm text-muted">No wallet entries.</p>}
  </section>
}

function Announcements() {
  const { data, error } = useFleetResource('/admin/announcements')
  const { mutate } = useFleet()
  const empty = { title: '', message: '', published: false }
  const [form, setForm] = useState(empty)
  const [id, setId] = useState(null)
  const [failure, setFailure] = useState('')
  async function save(event) {
    event.preventDefault()
    try {
      await mutate('/admin/announcements' + (id ? '/' + id : ''), id ? 'PATCH' : 'POST', form)
      setForm(empty); setId(null); setFailure('')
    } catch (e) { setFailure(e.message) }
  }
  async function remove(item) {
    if (!window.confirm('Delete this announcement?')) return
    try { await mutate('/admin/announcements/' + item.id, 'DELETE'); setFailure(''); if (id === item.id) { setId(null); setForm(empty) } }
    catch (e) { setFailure(e.message) }
  }
  return <section className="panel grid gap-4 p-6">
    <h2 className="text-xl font-semibold">Driver announcements</h2><Notice error={error || failure} />
    <form className="grid gap-4" onSubmit={save}>
      <label className="field-label">Title<input className="field" required maxLength={150} value={form.title} onChange={e => setForm({ ...form, title: e.target.value })} /></label>
      <label className="field-label">Message<textarea className="field" required maxLength={5000} value={form.message} onChange={e => setForm({ ...form, message: e.target.value })} /></label>
      <label className="flex gap-2"><input type="checkbox" checked={Boolean(Number(form.published))} onChange={e => setForm({ ...form, published: e.target.checked })} /> Publish to drivers</label>
      <div className="flex gap-2"><button className="button-primary">Save announcement</button>{id && <button type="button" className="button" onClick={() => { setId(null); setForm(empty) }}>Cancel</button>}</div>
    </form>
    {data?.map(item => <article key={item.id} className="border-t border-rule pt-4">
      <h3 className="font-semibold">{item.title} · {Number(item.published) ? 'Published' : 'Draft'}</h3><p className="my-2 whitespace-pre-wrap text-sm text-muted">{item.message}</p>
      <div className="flex gap-2"><button className="button" onClick={() => { setId(item.id); setForm({ title: item.title, message: item.message, published: Boolean(Number(item.published)) }) }}>Edit</button>
        <button className="button" onClick={() => remove(item)}>Delete</button></div>
    </article>)}
  </section>
}

function Policy() {
  const { data, error } = useFleetResource('/admin/policy')
  if (!data) return <Notice error={error} />
  return <PolicyForm key={JSON.stringify(data)} initial={data} />
}

function PolicyForm({ initial }) {
  const { mutate } = useFleet()
  const [form, setForm] = useState(initial)
  const [failure, setFailure] = useState('')
  async function submit(event) {
    event.preventDefault()
    try { await mutate('/admin/policy', 'PATCH', { ...form, commission_mmk: Number(form.commission_mmk),
      minimum_version: form.minimum_version || null, android_store_url: form.android_store_url || null, ios_store_url: form.ios_store_url || null,
      tile_template: form.tile_template || null, tile_attribution: form.tile_attribution || null,
      tile_attribution_url: form.tile_attribution_url || null }); setFailure('') }
    catch (e) { setFailure(e.message) }
  }
  return <form className="panel grid gap-4 p-6" onSubmit={submit}>
    <h2 className="text-xl font-semibold">Commission and app updates</h2>
    {[['commission_mmk', 'Commission per completed trip (MMK)'], ['minimum_version', 'Minimum app version (optional)'],
      ['android_store_url', 'Android store URL'], ['ios_store_url', 'iOS store URL'], ['tile_template', 'Map tile URL template'],
      ['tile_attribution', 'Map attribution'], ['tile_attribution_url', 'Map attribution URL']].map(([key, label]) =>
      <label className="field-label" key={key}>{label}<input className="field" placeholder={key === 'tile_template' ? 'https://tiles.example/{z}/{x}/{y}.png' : undefined} type={key === 'commission_mmk' ? 'number' : key.endsWith('_url') ? 'url' : 'text'}
        min={key === 'commission_mmk' ? 0 : undefined} required={key === 'commission_mmk'} value={form[key] ?? ''}
        onChange={e => setForm({ ...form, [key]: e.target.value })} /></label>)}
    <Notice error={failure} /><button className="button-primary">Save policy</button>
  </form>
}

export default function FleetTools() {
  const [tab, setTab] = useState('Wallets')
  return <>
    <PageHeading eyebrow="Fleet management" title="Driver tools" description="Manage wallet records, announcements and app policy." />
    <div className="mb-5 flex flex-wrap gap-2">{['Wallets', 'Announcements', 'Policy'].map(t =>
      <button key={t} className={tab === t ? 'button-primary' : 'button'} onClick={() => setTab(t)}>{t}</button>)}</div>
    {tab === 'Wallets' ? <Wallets /> : tab === 'Announcements' ? <Announcements /> : <Policy />}
  </>
}

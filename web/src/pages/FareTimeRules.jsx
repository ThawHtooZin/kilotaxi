import { useState } from 'react'
import { Clock, Pencil, Plus, Trash2 } from 'lucide-react'
import { useFleet, useFleetResource } from '../lib/FleetContext'
import { Notice } from '../components/PageParts'
import Modal from '../components/Modal'
import { money } from '../components/TripTable'

const clock = (minute) => String(Math.floor(minute / 60)).padStart(2, '0') + ':' + String(minute % 60).padStart(2, '0')
const minutes = (time) => { const [hour, minute] = time.split(':').map(Number); return hour * 60 + minute }

function RuleForm({ rule, onClose, onSave }) {
  const [form, setForm] = useState({
    name: rule?.name || '', start: clock(rule?.start_minute ?? 1320),
    end: clock(rule?.end_minute ?? 360), amount: rule?.amount ?? '', enabled: rule?.enabled ?? true,
  })
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  async function submit(event) {
    event.preventDefault()
    if (form.start === form.end) { setError('Start and end times must differ.'); return }
    setBusy(true)
    setError('')
    try {
      await onSave({ name: form.name.trim(), start_minute: minutes(form.start), end_minute: minutes(form.end),
        amount: Number(form.amount), enabled: form.enabled })
    } catch (failure) { setError(failure.message) } finally { setBusy(false) }
  }
  return <Modal title={rule ? 'Edit time rule' : 'Add time rule'} subtitle="Times use Myanmar time." onClose={onClose}>
    <form className="grid gap-4 sm:grid-cols-2" onSubmit={submit}>
      <label className="field-label sm:col-span-2">Rule name<input className="field" required maxLength={100}
        placeholder="Night fare" value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} /></label>
      {['start', 'end'].map((key) => <label className="field-label" key={key}>{key === 'start' ? 'Start time' : 'End time'}
        <input className="field" type="time" required value={form[key]} onChange={(e) => setForm({ ...form, [key]: e.target.value })} /></label>)}
      <label className="field-label sm:col-span-2">Extra amount (MMK)<input className="field" type="number" min="1" max="10000000" required
        value={form.amount} onChange={(e) => setForm({ ...form, amount: e.target.value })} /></label>
      <label className="flex items-center gap-2 text-sm font-medium"><input type="checkbox" className="accent-forest" checked={form.enabled}
        onChange={(e) => setForm({ ...form, enabled: e.target.checked })} /> Enabled</label>
      <div className="sm:col-span-2"><Notice error={error} /></div>
      <div className="flex justify-end gap-2 sm:col-span-2"><button type="button" className="button" onClick={onClose}>Cancel</button>
        <button className="button-primary" disabled={busy}>Save rule</button></div>
    </form>
  </Modal>
}

export default function FareTimeRules() {
  const { mutate } = useFleet()
  const { data, error } = useFleetResource('/admin/fare-time-rules')
  const [editing, setEditing] = useState(null)
  const [actionError, setActionError] = useState('')
  async function save(body) {
    await mutate('/admin/fare-time-rules' + (editing === 'new' ? '' : '/' + editing.id), editing === 'new' ? 'POST' : 'PATCH', body)
    setEditing(null)
  }
  async function remove(rule) {
    if (!window.confirm('Delete this time rule?')) return
    try { await mutate('/admin/fare-time-rules/' + rule.id, 'DELETE'); setActionError('') }
    catch (failure) { setActionError(failure.message) }
  }
  return <section className="panel mt-5 overflow-hidden">
    <div className="flex flex-wrap items-center justify-between gap-3 p-6">
      <div className="flex items-center gap-3"><span className="grid size-10 place-items-center rounded-xl bg-pale text-forest"><Clock size={21} /></span>
        <div><h2 className="text-xl font-semibold">Time based fares</h2>
          <p className="text-sm text-muted">Automatic daily charges for city and outside city trips. Times use Myanmar time.</p></div></div>
      <button className="button" onClick={() => setEditing('new')}><Plus size={16} /> Add time rule</button>
    </div>
    <Notice error={error || actionError} />
    {data?.length ? <div className="responsive-table"><table className="data-table">
      <thead><tr><th>Rule</th><th>Time range</th><th>Extra charge</th><th>Status</th><th>Actions</th></tr></thead>
      <tbody>{data.map((rule) => <tr key={rule.id}><td data-label="Rule" className="font-semibold">{rule.name}</td>
        <td data-label="Time range">{clock(rule.start_minute)} – {clock(rule.end_minute)} {rule.end_minute < rule.start_minute && <span className="text-xs text-muted">(+1 day)</span>}</td>
        <td data-label="Extra charge">+{money(rule.amount)} MMK</td><td data-label="Status">{rule.enabled ? 'Enabled' : 'Disabled'}</td>
        <td data-label=""><div className="flex gap-2"><button className="button" aria-label={'Edit ' + rule.name} onClick={() => setEditing(rule)}><Pencil size={15} /></button>
          <button className="button" aria-label={'Delete ' + rule.name} onClick={() => remove(rule)}><Trash2 size={15} /></button></div></td>
      </tr>)}</tbody>
    </table></div> : <p className="px-6 pb-6 text-sm text-muted">No time rules configured.</p>}
    <p className="border-t border-rule px-6 py-3 text-xs text-muted">Each matching range adds its charge once per trip. Overlapping ranges add together.</p>
    {editing && <RuleForm rule={editing === 'new' ? null : editing} onClose={() => setEditing(null)} onSave={save} />}
  </section>
}

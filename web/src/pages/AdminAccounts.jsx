import { useState } from 'react'
import { Plus, ShieldCheck, Trash2 } from 'lucide-react'
import { useFleet, useFleetResource } from '../lib/FleetContext'
import { Notice, PageHeading } from '../components/PageParts'
import Modal from '../components/Modal'
import { initials } from '../components/TripTable'

function AccountForm({ account, onClose, onSave }) {
  const [form, setForm] = useState({
    name: account?.name || '', email: account?.email || '', password: '', confirmation: '',
  })
  const [error, setError] = useState('')
  const [busy, setBusy] = useState(false)
  async function submit(event) {
    event.preventDefault()
    if (form.password !== form.confirmation) { setError('Passwords must match.'); return }
    setBusy(true)
    setError('')
    try {
      await onSave({
        name: form.name.trim(), email: form.email.trim(),
        ...(form.password ? { password: form.password, password_confirmation: form.confirmation } : {}),
      })
    } catch (failure) { setError(failure.message) } finally { setBusy(false) }
  }
  return <Modal title={account ? 'Edit admin account' : 'Add admin account'}
    subtitle="Admin accounts have access to the fleet dashboard." onClose={onClose}>
    <form className="grid gap-4" onSubmit={submit}>
      <label className="field-label">Name<input className="field" required maxLength={255}
        value={form.name} onChange={(event) => setForm({ ...form, name: event.target.value })} /></label>
      <label className="field-label">Email address<input className="field" type="email" required maxLength={255}
        autoComplete="off" value={form.email} onChange={(event) => setForm({ ...form, email: event.target.value })} /></label>
      <label className="field-label">{account ? 'New password (optional)' : 'Password'}
        <input className="field" type="password" autoComplete="new-password" minLength={10} maxLength={128}
          required={!account} value={form.password} onChange={(event) => setForm({ ...form, password: event.target.value })} /></label>
      <label className="field-label">Confirm password
        <input className="field" type="password" autoComplete="new-password" required={Boolean(form.password)}
          value={form.confirmation} onChange={(event) => setForm({ ...form, confirmation: event.target.value })} /></label>
      <Notice error={error} />
      <div className="flex justify-end gap-2">
        <button className="button" type="button" onClick={onClose}>Cancel</button>
        <button className="button-primary" disabled={busy}>{busy ? 'Saving…' : 'Save account'}</button>
      </div>
    </form>
  </Modal>
}

export default function AdminAccounts() {
  const { session, mutate, logout } = useFleet()
  const { data, error, loading } = useFleetResource('/admin/accounts')
  const [editing, setEditing] = useState(null)
  const [actionError, setActionError] = useState('')
  const [busyId, setBusyId] = useState(null)
  const isSelf = (account) => account.id === session?.id || account.email.toLowerCase() === session?.email?.toLowerCase()
  async function save(body) {
    const creating = editing === 'new'
    await mutate(creating ? '/admin/accounts' : '/admin/accounts/' + editing.id, creating ? 'POST' : 'PATCH', body)
    const self = !creating && isSelf(editing)
    setEditing(null)
    if (self) await logout()
  }
  async function action(account, remove = false) {
    if (remove && !window.confirm('Permanently delete this admin account?')) return
    setBusyId(account.id)
    setActionError('')
    try {
      await mutate('/admin/accounts/' + account.id, remove ? 'DELETE' : 'PATCH',
        remove ? undefined : { admin_enabled: !account.admin_enabled })
    } catch (failure) { setActionError(failure.message) } finally { setBusyId(null) }
  }
  return <>
    <PageHeading eyebrow="Administration" title="Admin accounts" description="Manage access to the fleet dashboard."
      action={<button className="button-primary" onClick={() => setEditing('new')}><Plus size={17} /> Add admin</button>} />
    <section className="panel overflow-hidden">
      <div className="flex items-center gap-3 border-b border-rule p-5 sm:px-6">
        <span className="grid size-10 place-items-center rounded-xl bg-pale text-forest"><ShieldCheck size={21} /></span>
        <div><h2 className="text-lg font-semibold">Dashboard access</h2>
          <p className="text-sm text-muted">All enabled admins can manage the dashboard and admin accounts.</p></div>
      </div>
      <Notice error={error || actionError} />
      {loading && !data ? <p className="p-6 text-muted">Loading accounts…</p> :
        <div className="responsive-table"><table className="data-table">
          <thead><tr><th>Admin</th><th>Status</th><th>Actions</th></tr></thead>
          <tbody>{data?.map((account) => <tr key={account.id}>
            <td data-label="Admin"><div className="flex items-center gap-3">
              <span className="grid size-9 shrink-0 place-items-center rounded-full bg-pale text-xs font-bold text-forest-dark">{initials(account.name)}</span>
              <div><p className="font-semibold">{account.name} {isSelf(account) && <span className="text-xs text-muted">(You)</span>}</p>
                <p className="text-sm text-muted">{account.email}</p></div>
            </div></td>
            <td data-label="Status"><span className={account.admin_enabled ? 'status-pill' : 'rounded-full bg-zinc-100 px-2.5 py-1 text-xs font-semibold text-zinc-600'}>
              {account.admin_enabled ? 'Enabled' : 'Disabled'}</span></td>
            <td data-label=""><div className="flex items-center gap-2">
              <button className="button" onClick={() => setEditing(account)}>Edit</button>
              {!isSelf(account) && <>
                <button className="button" disabled={busyId === account.id} onClick={() => action(account)}>{account.admin_enabled ? 'Disable' : 'Enable'}</button>
                <button className="button" disabled={busyId === account.id} aria-label={'Delete ' + account.name}
                  onClick={() => action(account, true)}><Trash2 size={16} /> Delete</button>
              </>}
            </div></td>
          </tr>)}</tbody>
        </table></div>}
    </section>
    {editing && <AccountForm account={editing === 'new' ? null : editing} onClose={() => setEditing(null)} onSave={save} />}
  </>
}

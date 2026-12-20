import { useState } from 'react'
import { Phone } from 'lucide-react'
import { useFleet, useFleetResource } from '../lib/FleetContext'
import { Notice, PageHeading } from '../components/PageParts'

function HotlineForm({ settings, fares }) {
  const { session, mutate } = useFleet()
  const [hotline, setHotline] = useState(settings.hotline || '')
  const [fare, setFare] = useState(settings.default_fare_id)
  const [error, setError] = useState('')
  const [saved, setSaved] = useState(false)
  const [busy, setBusy] = useState(false)
  async function submit(event) {
    event.preventDefault()
    if (!session) return
    setBusy(true); setError(''); setSaved(false)
    try {
      await mutate('/admin/settings', 'PATCH', { hotline: hotline.trim() || null, default_fare_id: Number(fare) })
      setSaved(true)
    } catch (failure) { setError(failure.message) } finally { setBusy(false) }
  }
  return <form className="panel grid max-w-2xl gap-5 p-6" onSubmit={submit}>
    <div className="flex items-center gap-3"><span className="grid size-10 place-items-center rounded-lg bg-pale text-forest"><Phone size={19} /></span>
      <div><h2 className="text-lg font-semibold">Passenger contact</h2><p className="text-sm text-muted">Shown on the mobile passenger screen.</p></div></div>
    <label className="field-label">Taxi hotline number<input className="field" type="tel" maxLength={40} placeholder="+95 ..." value={hotline} onChange={(event) => { setHotline(event.target.value); setSaved(false) }} /></label>
    <label className="field-label">Default fare preset<select className="field" required value={fare || ''} onChange={(event) => { setFare(event.target.value); setSaved(false) }}>
      {fares?.map((item) => <option value={item.id} key={item.id}>{item.name}</option>)}
    </select></label>
    <Notice error={error} />
    {saved && <p role="status" className="text-sm font-semibold text-forest">Settings saved.</p>}
    <div><button className="button-primary" disabled={busy}>Save settings</button></div>
  </form>
}

export default function Hotline() {
  const settings = useFleetResource('/admin/settings')
  const fares = useFleetResource('/admin/fares')
  return <>
    <PageHeading eyebrow="Fleet management" title="Taxi hotline" description="Manage the number displayed to passengers and the default fare." />
    <Notice error={settings.error || fares.error} />
    {settings.data && fares.data && <HotlineForm key={JSON.stringify(settings.data)} settings={settings.data} fares={fares.data} />}
  </>
}

import { useEffect, useRef, useState } from 'react'
import L from 'leaflet'
import 'leaflet/dist/leaflet.css'
import { useFleet } from '../lib/FleetContext'
import { request } from '../lib/api'
import { fetchLiveRoutes, liveSegments } from '../lib/liveMap'
import { vehicleIcon } from '../lib/vehicleIcons'
import { addChargeMarkers } from '../components/ChargeMarkers'
import { PageHeading, Notice } from '../components/PageParts'
import DriverPhoto from '../components/DriverPhoto'

export default function LiveMap() {
  const { session } = useFleet()
  const element = useRef(null)
  const map = useRef(null)
  const layers = useRef(new Map())
  const data = useRef(new Map())
  const [selected, setSelected] = useState('')
  const [trips, setTrips] = useState([])
  const [error, setError] = useState('')

  useEffect(() => {
    const currentLayers = layers.current
    const currentData = data.current
    const instance = L.map(element.current).setView([16.84, 96.15], 12)
    map.current = instance
    L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
      maxZoom: 19, attribution: '&copy; <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noreferrer">OpenStreetMap</a> contributors',
    }).addTo(instance)
    const resize = new ResizeObserver(() => instance.invalidateSize())
    resize.observe(element.current)
    return () => {
      resize.disconnect()
      instance.remove()
      map.current = null
      currentLayers.clear()
      currentData.clear()
    }
  }, [])

  useEffect(() => {
    if (!session?.token) return
    let cancelled = false
    let timer
    async function poll() {
      try {
        const list = await request('/admin/live-trips', { token: session.token })
        if (cancelled) return
        const ids = new Set(list.map((trip) => trip.id))
        for (const [id, layer] of layers.current) {
          if (!ids.has(id)) {
            layer.remove()
            layers.current.delete(id)
            data.current.delete(id)
          }
        }
        const routes = new Map(await fetchLiveRoutes(list, data.current, session.token))
        if (cancelled) return
        for (const trip of list) {
          const route = routes.get(trip.id)
          const samples = route.samples
          data.current.set(trip.id, route)
          const old = layers.current.get(trip.id)
          if (old) old.remove()
          const layer = L.layerGroup().addTo(map.current)
          layers.current.set(trip.id, layer)
          const points = samples.map((sample) => [sample.latitude, sample.longitude])
          if (points.length > 1) {
            for (const segment of liveSegments(samples)) {
              if (segment.length < 2) continue
              L.polyline(segment, { color: '#b45309', weight: 5 }).addTo(layer)
                .on('click', () => map.current.fitBounds(L.latLngBounds(points), { padding: [35, 35], maxZoom: 17 }))
            }
          }
          if (points.length) {
            const icon = L.icon({ iconUrl: vehicleIcon(trip.driver?.vehicle_model), iconSize: [28, 46], iconAnchor: [14, 23] })
            const name = document.createElement('span')
            name.textContent = (trip.driver?.name || 'Driver') + (trip.stale ? ' · Stale' : '')
            L.marker(points.at(-1), { icon }).bindTooltip(name).addTo(layer)
          }
          addChargeMarkers(layer, route.events)
        }
        if (cancelled) return
        setTrips(list)
        setError('')
      } catch (failure) {
        if (!cancelled) setError('Live updates unavailable. ' + failure.message)
      } finally {
        if (!cancelled) timer = setTimeout(poll, 3000)
      }
    }
    void poll()
    return () => { cancelled = true; clearTimeout(timer) }
  }, [session?.token])

  function select(id) {
    setSelected(id)
    center(id)
  }
  function center(id) {
    const samples = data.current.get(Number(id))?.samples
    const last = samples?.at(-1)
    if (last) map.current?.setView([last.latitude, last.longitude], 16)
  }
  function fit(id) {
    const samples = data.current.get(Number(id))?.samples || []
    if (samples.length) map.current?.fitBounds(L.latLngBounds(samples.map((s) => [s.latitude, s.longitude])), { padding: [35, 35], maxZoom: 17 })
  }

  return <>
    <PageHeading eyebrow="Fleet operations" title="Live Map" description="Departed trips update every three seconds when connected." />
    <section className="panel p-4 sm:p-5">
      <div className="mb-4 flex flex-wrap items-end gap-3">
        <label className="field-label min-w-0 flex-1">Driver
          <select className="field" value={selected} onChange={(event) => select(event.target.value)}>
            <option value="">Select a driver</option>
            {trips.map((trip) => <option key={trip.id} value={trip.id}>{trip.driver?.name || 'Driver'}{trip.stale ? ' · Stale' : ''}</option>)}
          </select>
        </label>
        <button className="button" disabled={!selected} onClick={() => fit(selected)}>Fit trail</button>
      </div>
      <Notice error={error} />
      <div ref={element} className="h-[60dvh] min-h-72 w-full rounded-xl" role="region" aria-label="Live fleet map" />
      <p className="mt-3 text-sm text-muted">{trips.length} active trips</p>
      <div className="mt-3 grid gap-2 sm:grid-cols-2 xl:grid-cols-3">
        {trips.map((trip) => <button key={trip.id} className="button flex-wrap justify-between" onClick={() => select(String(trip.id))}>
          <span className="flex items-center gap-2"><DriverPhoto driver={trip.driver} className="size-9" />{trip.driver?.name || 'Driver'}</span>
          <span className="text-xs text-muted">{trip.stale ? 'Stale' : 'Last update'} · {trip.last_received_at ? new Date(trip.last_received_at).toLocaleTimeString() : '—'}</span>
        </button>)}
      </div>
    </section>
  </>
}

import { useEffect, useMemo, useRef, useState } from 'react'
import L from 'leaflet'
import { LocateFixed, Maximize2, Minimize2 } from 'lucide-react'
import 'leaflet/dist/leaflet.css'

const empty = []

export default function RouteMap({ segments = empty, gpsSamples = empty, mode = 'gps' }) {
  const container = useRef(null)
  const map = useRef(null)
  const routeBounds = useRef(null)
  const [expanded, setExpanded] = useState(false)
  const [showGps, setShowGps] = useState(false)
  const displayed = useMemo(() => showGps
    ? gpsSamples.map((segment) => segment.map((sample) => [sample.lat, sample.lng]))
    : segments, [showGps, gpsSamples, segments])
  const paths = useMemo(() => displayed.map((segment) => segment.filter((point) =>
    Array.isArray(point) && point.length >= 2 &&
    Number.isFinite(Number(point[0])) && Number.isFinite(Number(point[1])) &&
    Math.abs(Number(point[0])) <= 90 && Math.abs(Number(point[1])) <= 180
  ).map(([lat, lng]) => [Number(lat), Number(lng)])).filter((segment) => segment.length), [displayed])
  const hasRoute = paths.length > 0

  useEffect(() => {
    if (!hasRoute || !container.current) return
    const instance = L.map(container.current, { scrollWheelZoom: true }).setView(paths[0][0], 15)
    map.current = instance
    L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', {
      maxZoom: 19,
      attribution: '&copy; <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noreferrer">OpenStreetMap</a> contributors',
    }).addTo(instance)

    paths.forEach((path, index) => {
      if (path.length > 1) {
        L.polyline(path, { color: '#b45309', weight: 5, opacity: 0.9 })
          .bindTooltip('Route segment ' + (index + 1))
          .addTo(instance)
      } else {
        L.circleMarker(path[0], { radius: 4, color: '#b45309' }).addTo(instance)
      }
    })
    const first = paths[0][0]
    const last = paths.at(-1).at(-1)
    const marker = (point, color, label) => L.circleMarker(point, {
      radius: 8, color: '#ffffff', weight: 2, fillColor: color, fillOpacity: 1,
    }).bindTooltip(label).addTo(instance)
    marker(first, '#15803d', 'Start')
    marker(last, '#b91c1c', 'End')
    routeBounds.current = L.latLngBounds(paths.flat())
    instance.fitBounds(routeBounds.current, { padding: [32, 32], maxZoom: 17 })

    if (gpsSamples.length) {
      instance.on('click', (event) => {
        let nearest = null
        let distance = Infinity
        const scale = Math.cos(event.latlng.lat * Math.PI / 180)
        for (const sample of gpsSamples.flat()) {
          const delta = (sample.lat - event.latlng.lat) ** 2 +
            ((sample.lng - event.latlng.lng) * scale) ** 2
          if (delta < distance) {
            nearest = sample
            distance = delta
          }
        }
        if (!nearest) return
        const info = document.createElement('div')
        const lines = [
          'Nearest recorded GPS point',
          new Date(nearest.timestamp * 1000).toLocaleString(),
          nearest.lat.toFixed(6) + ', ' + nearest.lng.toFixed(6),
          nearest.accuracy == null ? 'Accuracy unavailable' : 'Accuracy: ' + nearest.accuracy + ' m',
        ]
        lines.forEach((line) => {
          const row = document.createElement('div')
          row.textContent = line
          info.appendChild(row)
        })
        L.popup().setLatLng([nearest.lat, nearest.lng]).setContent(info).openOn(instance)
      })
    }

    const observer = new ResizeObserver(() => instance.invalidateSize())
    observer.observe(container.current)
    return () => {
      observer.disconnect()
      instance.remove()
      map.current = null
      routeBounds.current = null
    }
  }, [hasRoute, paths, gpsSamples])

  function fitRoute() {
    if (map.current && routeBounds.current) {
      map.current.fitBounds(routeBounds.current, { padding: [32, 32], maxZoom: 17 })
    }
  }

  if (!hasRoute) return <p className="text-sm text-muted">No GPS route was recorded.</p>

  return <div>
    <div className="mb-2 flex flex-wrap items-center justify-between gap-2">
      <div className="flex items-center gap-3 text-xs text-muted">
        <span className="flex items-center gap-1.5"><i className="h-2.5 w-2.5 rounded-full bg-green-700" /> Start</span>
        <span className="flex items-center gap-1.5"><i className="h-2.5 w-2.5 rounded-full bg-red-700" /> End</span>
      </div>
      <div className="flex flex-wrap gap-2">
        {mode === 'road' && gpsSamples.length > 0 && <button type="button" className="button min-h-8 px-2 py-1"
          aria-pressed={showGps} onClick={() => setShowGps(!showGps)}>
          {showGps ? 'Show road match' : 'Show raw GPS'}
        </button>}
        <button type="button" className="button min-h-8 px-2 py-1" onClick={fitRoute}><LocateFixed size={15} /> Fit route</button>
        <button type="button" className="button min-h-8 px-2 py-1" onClick={() => setExpanded(!expanded)} aria-expanded={expanded}>
          {expanded ? <Minimize2 size={15} /> : <Maximize2 size={15} />} {expanded ? 'Collapse' : 'Expand'}
        </button>
      </div>
    </div>
    <div className="overflow-hidden rounded-xl border border-rule">
      <div ref={container} className={expanded ? 'h-[55vh] min-h-72 w-full' : 'h-72 w-full'}
        role="region" aria-label="Interactive recorded trip map" />
    </div>
    <p className="mt-1 text-xs text-muted">Drag to pan. Use + / − or the scroll wheel to zoom.{gpsSamples.length > 0 && ' Click the map to inspect the nearest GPS point.'}</p>
  </div>
}

import L from 'leaflet'

const symbols = {
  one_drop: '↘', passenger: '♟', luggage: '▣', airport: '✈',
  pet: '●', highway: '↝', bridge: '≈', night: '☾', demand: '$', extra: '$',
}

export function addChargeMarkers(layer, events) {
  const grouped = new Map()
  for (const event of events || []) {
    if (event.fix_status !== 'valid' || event.latitude == null || event.longitude == null) continue
    const key = event.latitude + ',' + event.longitude
    grouped.set(key, [...(grouped.get(key) || []), event])
  }
  for (const group of grouped.values()) {
    const first = group[0]
    const symbol = first.type === 'one_drop' ? symbols.one_drop : (symbols[first.icon] || symbols.extra)
    const icon = L.divIcon({
      className: 'charge-map-icon',
      html: '<span>' + symbol + (group.length > 1 ? ' ' + group.length : '') + '</span>',
      iconSize: [28, 28], iconAnchor: [14, 14],
    })
    const details = document.createElement('div')
    for (const event of group) {
      const item = document.createElement('div')
      item.textContent = event.label + ' · ' + new Date(event.occurred_at).toLocaleString() +
        ' · ' + Number(event.latitude).toFixed(6) + ', ' + Number(event.longitude).toFixed(6)
      details.appendChild(item)
    }
    L.marker([first.latitude, first.longitude], { icon }).bindPopup(details)
      .bindTooltip(first.label).addTo(layer)
  }
}

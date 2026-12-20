const width = 480
const height = 260
const tileSize = 256

function project([latitude, longitude], zoom) {
  const size = tileSize * 2 ** zoom
  const lat = Math.max(-85.0511, Math.min(85.0511, latitude)) * Math.PI / 180
  return [
    (longitude + 180) / 360 * size,
    (1 - Math.asinh(Math.tan(lat)) / Math.PI) / 2 * size,
  ]
}

function bounds(segments, zoom) {
  return segments.flat().reduce((box, point) => {
    const [x, y] = project(point, zoom)
    return {
      left: Math.min(box.left, x), right: Math.max(box.right, x),
      top: Math.min(box.top, y), bottom: Math.max(box.bottom, y),
    }
  }, { left: Infinity, right: -Infinity, top: Infinity, bottom: -Infinity })
}

export default function RouteMap({ segments }) {
  const points = segments.flat()
  if (!points.length) return <p className="text-sm text-muted">No GPS route was recorded.</p>

  let zoom = points.length === 1 ? 15 : 17
  let box = bounds(segments, zoom)
  while (zoom > 2 && (box.right - box.left > width - 36 || box.bottom - box.top > height - 36)) {
    box = bounds(segments, --zoom)
  }
  const left = (box.left + box.right - width) / 2
  const top = (box.top + box.bottom - height) / 2
  const count = 2 ** zoom
  const tiles = []
  for (let x = Math.floor(left / tileSize); x <= Math.floor((left + width) / tileSize); x++) {
    for (let y = Math.floor(top / tileSize); y <= Math.floor((top + height) / tileSize); y++) {
      if (y < 0 || y >= count) continue
      const wrappedX = ((x % count) + count) % count
      tiles.push(<image key={x + '/' + y} href={'https://tile.openstreetmap.org/' + zoom + '/' + wrappedX + '/' + y + '.png'}
        x={x * tileSize - left} y={y * tileSize - top} width={tileSize} height={tileSize} />)
    }
  }
  const screen = (point) => {
    const [x, y] = project(point, zoom)
    return [x - left, y - top]
  }
  const [startX, startY] = screen(points[0])
  const [endX, endY] = screen(points.at(-1))
  return <div className="overflow-hidden rounded-xl border border-rule">
    <svg viewBox={'0 0 ' + width + ' ' + height} role="img" aria-label="Recorded trip route" className="block w-full bg-paper">
      {tiles}
      {segments.map((segment, index) => <polyline key={index} fill="none" stroke="#d97706" strokeWidth="4"
        strokeLinecap="round" strokeLinejoin="round" points={segment.map((point) => screen(point).join(',')).join(' ')} />)}
      <circle cx={startX} cy={startY} r="6" fill="#15803d" stroke="white" strokeWidth="2" />
      <circle cx={endX} cy={endY} r="6" fill="#b91c1c" stroke="white" strokeWidth="2" />
    </svg>
    <div className="bg-surface px-2 py-1 text-right text-xs text-muted">
      <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noreferrer">© OpenStreetMap contributors</a>
    </div>
  </div>
}

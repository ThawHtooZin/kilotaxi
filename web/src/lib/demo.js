const names = ['Aung Min', 'Nay Lin', 'Ko Htet', 'Moe Aung', 'Thura Win', 'Zaw Zaw', 'Min Khant', 'Kyaw Zin', 'Sai Tun', 'Aye Chan', 'Ye Naing', 'Hlaing Oo']
const models = ['Toyota Vitz', 'Honda Fit', 'Toyota Belta', 'Toyota Axio']
const drivers = names.map((name, index) => ({
  id: index + 1, name, phone: '', vehicle_model: models[index % models.length],
  registration: 'YGN ' + (2400 + index * 37), enabled: index !== 10,
}))
const fares = [{ id: 1, name: 'City standard', base_fare: 1500, included_meters: 1000, per_km: 700, per_wait_minute: 100, minimum_fare: 2000, waiting_kph: 5, rounding: 100 }]
const settings = { id: 1, hotline: '+95 9 000 000 000', default_fare_id: 1 }

function dayKey(date) {
  const parts = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Yangon', year: 'numeric', month: '2-digit', day: '2-digit' }).formatToParts(date)
  const value = (type) => parts.find((part) => part.type === type).value
  return value('year') + '-' + value('month') + '-' + value('day')
}

const trips = []
const today = new Date()
for (let day = 29; day >= 0; day--) {
  const count = 5 + ((day * 7 + 3) % 8)
  for (let index = 0; index < count; index++) {
    const driver = drivers[(day + index * 2) % 9]
    const ended = new Date(today.getTime() - day * 86400000 - (count - index) * 1200000)
    const total = 3200 + ((day * 13 + index * 7) % 48) * 100
    trips.push({
      id: trips.length + 1, client_id: 'preview-' + trips.length, driver,
      started_at: new Date(ended.getTime() - 1200000).toISOString(), ended_at: ended.toISOString(),
      distance_m: 3200 + ((day + index * 3) % 60) * 100,
      active_seconds: 1200, waiting_seconds: 60, total_mmk: total,
      breakdown: { base_mmk: 1500, distance_mmk: total - 1600, waiting_mmk: 100, extras_mmk: 0, adjustment_mmk: 0 },
      extras: [], fare_snapshot: fares[0],
    })
  }
}
trips.sort((a, b) => new Date(b.ended_at) - new Date(a.ended_at))

export function demoData(path) {
  const url = new URL(path, 'http://preview.local')
  const search = (url.searchParams.get('search') || '').toLowerCase()
  if (url.pathname === '/admin/overview') {
    const period = Number(url.searchParams.get('period') || 7)
    const daily = Array.from({ length: period }, (_, i) => {
      const date = dayKey(new Date(today.getTime() - (period - 1 - i) * 86400000))
      return { date, total_mmk: trips.filter((trip) => dayKey(new Date(trip.ended_at)) === date).reduce((sum, trip) => sum + trip.total_mmk, 0) }
    })
    const days = new Set(daily.map((item) => item.date))
    const selected = trips.filter((trip) => days.has(dayKey(new Date(trip.ended_at))))
    return {
      totals: {
        revenue_mmk: selected.reduce((sum, trip) => sum + trip.total_mmk, 0),
        trip_count: selected.length, active_drivers: new Set(selected.map((trip) => trip.driver.id)).size,
        distance_m: selected.reduce((sum, trip) => sum + trip.distance_m, 0), driver_count: drivers.length,
      },
      daily, recent_trips: selected.slice(0, 6),
    }
  }
  if (url.pathname === '/admin/drivers') return drivers.filter((driver) => (driver.name + ' ' + driver.registration).toLowerCase().includes(search))
  if (url.pathname === '/admin/trips') {
    const selected = trips.filter((trip) => (trip.driver.name + ' ' + trip.driver.registration).toLowerCase().includes(search))
    const page = Number(url.searchParams.get('page') || 1)
    return { data: selected.slice((page - 1) * 20, page * 20), current_page: page, last_page: Math.max(1, Math.ceil(selected.length / 20)) }
  }
  if (url.pathname === '/admin/fares') return fares
  if (url.pathname === '/admin/extra-charges') return []
  if (url.pathname === '/admin/settings') return settings
  return null
}

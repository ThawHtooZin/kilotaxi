import { request } from './api'

export async function fetchLiveRoutes(trips, previous, token) {
  return Promise.all(trips.map(async (trip) => {
    const cached = previous.get(trip.id) || { samples: [], events: [] }
    const after = cached.samples.at(-1)?.sequence
    const route = await request('/admin/live-trips/' + trip.id + '/route' +
      (after == null ? '' : '?after=' + after), { token })
    return [trip.id, { samples: [...cached.samples, ...route.samples], events: route.charge_events }]
  }))
}

export function liveSegments(samples) {
  const segments = []
  let previous
  for (const sample of samples) {
    const time = new Date(sample.recorded_at).getTime()
    if (!previous || time - previous > 60000) segments.push([])
    segments.at(-1).push([sample.latitude, sample.longitude])
    previous = time
  }
  return segments
}

const baseUrl = (import.meta.env.PROD
  ? '/api/v1'
  : import.meta.env.VITE_API_URL || 'http://localhost:8000/api/v1').replace(/\/$/, '')
const sessionKey = 'kilo-taxi-admin'

export function readSession() {
  try {
    return JSON.parse(sessionStorage.getItem(sessionKey) || 'null')
  } catch {
    return null
  }
}

export function writeSession(session) {
  if (session) sessionStorage.setItem(sessionKey, JSON.stringify(session))
  else sessionStorage.removeItem(sessionKey)
}

export async function request(path, { method = 'GET', body, token, signal } = {}) {
  const multipart = body instanceof FormData
  const response = await fetch(baseUrl + path, {
    method,
    signal,
    headers: {
      Accept: 'application/json',
      ...(body && !multipart ? { 'Content-Type': 'application/json' } : {}),
      ...(token ? { Authorization: 'Bearer ' + token } : {}),
    },
    ...(body ? { body: multipart ? body : JSON.stringify(body) } : {}),
  })
  const data = await response.json().catch(() => null)
  if (!response.ok) {
    if (response.status === 413) throw new Error('The server rejected the upload because it is too large. Check the server upload limit.')
    if ((response.status === 401 || response.status === 403) && token) {
      window.dispatchEvent(new CustomEvent('fleet-session-expired', { detail: token }))
    }
    const detail = data?.errors && Object.values(data.errors).flat().join(' ')
    throw new Error(detail || data?.message || `Request failed (HTTP ${response.status}). Check the API connection and server logs.`)
  }
  if (!data || typeof data !== 'object') throw new Error('Unexpected response from the fleet API.')
  return data
}

export async function fetchDriverPhoto(id, token, signal) {
  const response = await fetch(baseUrl + '/admin/drivers/' + id + '/photo', {
    headers: { Authorization: 'Bearer ' + token },
    signal,
  })
  if (!response.ok) throw new Error('Could not load driver photo.')
  return response.blob()
}

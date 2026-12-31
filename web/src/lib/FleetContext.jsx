import { createContext, useContext, useEffect, useState } from 'react'
import { readSession, request, writeSession } from './api'

const FleetContext = createContext(null)

export function FleetProvider({ children }) {
  const [storedSession] = useState(readSession)
  const [session, setSession] = useState(null)
  const [checkingSession, setCheckingSession] = useState(Boolean(storedSession?.token))
  const [authMessage, setAuthMessage] = useState('')
  const [revision, setRevision] = useState(0)

  function saveSession(value) {
    writeSession(value)
    setSession(value)
    setRevision((current) => current + 1)
  }

  useEffect(() => {
    function expired(event) {
      if (readSession()?.token !== event.detail) return
      writeSession(null)
      setSession(null)
      setAuthMessage('Your session has expired. Please sign in again.')
    }
    window.addEventListener('fleet-session-expired', expired)
    return () => window.removeEventListener('fleet-session-expired', expired)
  }, [])

  useEffect(() => {
    if (!storedSession?.token) return
    const controller = new AbortController()
    async function verify() {
      try {
        const profile = await request('/admin/me', { token: storedSession.token, signal: controller.signal })
        if (controller.signal.aborted) return
        if (!profile.email || !profile.name) throw new Error('Could not verify your admin session.')
        const verified = { token: storedSession.token, ...profile }
        writeSession(verified)
        setSession(verified)
      } catch (failure) {
        if (controller.signal.aborted) return
        writeSession(null)
        setSession(null)
        setAuthMessage(failure.message || 'Could not verify your session. Please sign in again.')
      } finally {
        if (!controller.signal.aborted) setCheckingSession(false)
      }
    }
    void verify()
    return () => controller.abort()
  }, [storedSession])

  async function login(email, password) {
    const result = await request('/admin/login', { method: 'POST', body: { email: email.trim(), password } })
    if (!result.token || !result.email || !result.name) throw new Error('Unexpected sign-in response from the fleet API.')
    saveSession(result)
    setAuthMessage('')
  }

  async function logout() {
    const token = session?.token
    saveSession(null)
    setAuthMessage('')
    if (token) {
      try { await request('/admin/logout', { method: 'POST', token }) } catch { /* Local access is already cleared. */ }
    }
  }

  function refresh() {
    setRevision((current) => current + 1)
  }

  async function mutate(path, method, body) {
    if (!session?.token) throw new Error('Sign in to continue.')
    const result = await request(path, { method, body, token: session.token })
    refresh()
    return result
  }

  return <FleetContext.Provider value={{
    session, checkingSession, authMessage, login, logout, mutate, refresh, revision,
  }}>{children}</FleetContext.Provider>
}

export function useFleet() {
  return useContext(FleetContext)
}

export function useFleetResource(path) {
  const { session, revision } = useFleet()
  const token = session?.token
  const requestKey = path + '|' + revision + '|' + (token || '')
  const [state, setState] = useState({ key: null, data: null, error: '' })

  useEffect(() => {
    if (!token) return
    const controller = new AbortController()
    request(path, { token, signal: controller.signal })
      .then((data) => { if (!controller.signal.aborted) setState({ key: requestKey, data, error: '' }) })
      .catch((error) => { if (!controller.signal.aborted) setState({ key: requestKey, data: null, error: error.message }) })
    return () => controller.abort()
  }, [path, token, requestKey])

  return state.key === requestKey
    ? { data: state.data, error: state.error, loading: false }
    : { data: null, error: '', loading: Boolean(token) }
}

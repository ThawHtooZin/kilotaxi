import { useEffect, useState } from 'react'
import { UserRound } from 'lucide-react'
import { fetchDriverPhoto } from '../lib/api'
import { useFleet } from '../lib/FleetContext'

export default function DriverPhoto({ driver, token, file, className = 'size-12', large = false }) {
  const { session } = useFleet()
  token = token || session?.token
  const [url, setUrl] = useState('')
  const [failed, setFailed] = useState(false)
  useEffect(() => {
    const abort = new AbortController()
    let objectUrl
    setUrl('')
    setFailed(false)
    async function load() {
      try {
        const blob = file || (driver?.has_profile_photo && token
          ? await fetchDriverPhoto(driver.id, token, abort.signal) : null)
        if (!blob || abort.signal.aborted) return
        objectUrl = URL.createObjectURL(blob)
        setUrl(objectUrl)
      } catch { if (!abort.signal.aborted) setFailed(true) }
    }
    void load()
    return () => { abort.abort(); if (objectUrl) URL.revokeObjectURL(objectUrl) }
  }, [driver?.id, driver?.has_profile_photo, token, file])
  return url
    ? <img src={url} alt="Driver profile" onError={() => { setUrl(''); setFailed(true) }} className={className + ' shrink-0 rounded-xl ' + (large ? 'bg-paper object-contain' : 'object-cover')} />
    : failed && large ? <span className={className + ' grid place-items-center rounded-xl bg-pale text-sm text-red-700'}>Photo could not be loaded.</span>
    : <span className={className + ' grid shrink-0 place-items-center rounded-xl bg-pale text-xs font-bold text-forest-dark'}><UserRound size={20} aria-label="No driver photo" /></span>
}


import { Search } from 'lucide-react'

export function PageHeading({ eyebrow, title, description, action }) {
  return <div className="mb-7 flex flex-wrap items-end justify-between gap-4">
    <div><p className="eyebrow">{eyebrow}</p><h1 className="mt-2 text-3xl font-semibold tracking-[-0.045em] sm:text-[40px] sm:leading-tight">{title}</h1>
      <p className="mt-2 text-sm text-muted sm:text-base">{description}</p></div>
    {action}
  </div>
}

export function SearchField({ value, onChange, placeholder }) {
  return <label className="relative block w-full sm:w-72">
    <Search size={17} className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-muted" />
    <input className="field pl-9" type="search" aria-label={placeholder} placeholder={placeholder} value={value} onChange={(event) => onChange(event.target.value)} />
  </label>
}

export function Notice({ error }) {
  return error ? <p role="alert" className="my-4 rounded-lg border border-red-200 bg-red-50 p-3 text-sm text-red-800">{error}</p> : null
}

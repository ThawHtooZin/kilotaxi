const modelIcons = {
  // Add supplied top-down vehicle artwork here using lowercase model names.
}

export function vehicleIcon(model) {
  return modelIcons[(model || '').trim().toLowerCase()] || `${import.meta.env.BASE_URL}default-taxi.svg`
}

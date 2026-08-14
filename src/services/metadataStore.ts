// Simple localStorage-backed metadata store for screen field metadata
export function metadataKey(screenKey: string) {
  return `screenMeta:${screenKey}`
}

export function loadMetadata(screenKey: string) {
  try {
    const raw = localStorage.getItem(metadataKey(screenKey))
    if (!raw) return {}
    return JSON.parse(raw || '{}')
  } catch (e) { return {} }
}

export function saveMetadata(screenKey: string, data: any) {
  try { localStorage.setItem(metadataKey(screenKey), JSON.stringify(data)) } catch (e) {}
}

export function exportAllMetadata() {
  const out: any = {}
  for (let i = 0; i < localStorage.length; i++) {
    const k = localStorage.key(i) || ''
    if (k.startsWith('screenMeta:')) {
      try { out[k.replace('screenMeta:','')] = JSON.parse(localStorage.getItem(k) || '{}') } catch (e) {}
    }
  }
  return out
}

export function importAllMetadata(obj: any) {
  try {
    Object.entries(obj).forEach(([screenKey, data]) => {
      try { localStorage.setItem(metadataKey(screenKey), JSON.stringify(data)) } catch (e) {}
    })
  } catch (e) {}
}

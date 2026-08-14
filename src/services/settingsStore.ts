// Simple settings persistence (localStorage)
export type AppSettings = {
  swaggerPath?: string
  scriptPath?: string
  outputPath?: string
  runnerUrl?: string
  extraArgs?: string
}

const SETTINGS_KEY = 'falak:app:settings'

export function loadSettings(): AppSettings {
  try {
    const raw = localStorage.getItem(SETTINGS_KEY)
    if (!raw) return {}
    return JSON.parse(raw || '{}')
  } catch (e) { return {} }
}

export function saveSettings(s: AppSettings) {
  try { localStorage.setItem(SETTINGS_KEY, JSON.stringify(s || {})) } catch (e) {}
}

export function clearSettings() { try { localStorage.removeItem(SETTINGS_KEY) } catch (e) {} }

export default { loadSettings, saveSettings, clearSettings }

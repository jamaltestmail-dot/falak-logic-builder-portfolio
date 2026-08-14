const DEFAULT_RUNNER = 'http://localhost:3001'

function getRunnerUrl() {
  try {
    const stored = localStorage.getItem('runnerUrl')
    return stored || DEFAULT_RUNNER
  } catch (e) {
    return DEFAULT_RUNNER
  }
}

export async function runCommand(command: string, opts: { runnerUrl?: string, timeoutMs?: number, metadata?: any } = {}) {
  const runnerUrl = (opts.runnerUrl || getRunnerUrl()).replace(/\/$/, '')
  const url = `${runnerUrl}/run`
  const controller = new AbortController()
  const timeout = opts.timeoutMs || 30_000
  const id = setTimeout(() => controller.abort(), timeout)

  const token = (() => {
    try { return localStorage.getItem('runnerToken') || '' } catch { return '' }
  })()
  const body: any = { command, token }
  if (opts.metadata) body.metadata = opts.metadata

  const res = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
    signal: controller.signal
  }).catch(err => { clearTimeout(id); throw err })

  clearTimeout(id)
  if (!res.ok) {
    const err = await res.json().catch(() => ({ message: 'unknown' }))
    throw new Error(err.error || err.message || `runner failed: ${res.status}`)
  }
  return await res.json()
}

export async function checkRunnerHealth(runnerUrl?: string) {
  const url = (runnerUrl || getRunnerUrl()).replace(/\/$/, '') + '/health'
  try {
    const res = await fetch(url, { method: 'GET' })
    if (!res.ok) return { ok: false, status: res.status }
    return { ok: true, status: res.status, data: await res.json() }
  } catch (err: any) {
    return { ok: false, error: err?.message || String(err) }
  }
}

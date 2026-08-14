export async function loadSwagger(url: string) {
  // Try a few common locations for swagger.json to be robust in dev/prod
  const candidates = [url, './swagger.json', '/swagger.json', 'swagger.json']
  let lastErr: any = null
  for (const u of candidates) {
    try {
      const resp = await fetch(u)
      if (!resp.ok) throw new Error(`not found (${u})`) 
      return await resp.json()
    } catch (err: any) {
      lastErr = err
      // continue to next candidate
    }
  }
  throw new Error('swagger not found: ' + (lastErr?.message || 'unknown'))
}

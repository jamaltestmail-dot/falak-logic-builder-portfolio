import React, { useEffect, useState } from 'react'
import { loadSwagger } from '../services/swagger'
import { runCommand, checkRunnerHealth } from '../services/runner'
import settingsStore, { AppSettings } from '../services/settingsStore'

export default function SettingsPanel({ swagger, setSwagger, loadDefaultSwagger, appendLog }: any) {
  const [settings, setSettings] = useState<AppSettings>({})
  const [runnerStatus, setRunnerStatus] = useState<string>('unknown')
  const [testRunning, setTestRunning] = useState(false)

  useEffect(() => { setSettings(settingsStore.loadSettings() || {}) }, [])

  function updateField<K extends keyof AppSettings>(k: K, v: AppSettings[K]) {
    setSettings(prev => ({ ...prev, [k]: v }))
  }

  function handleSave() {
    settingsStore.saveSettings(settings)
    appendLog('Settings saved')
  }

  async function handleUploadSwaggerFile(f: File | null) {
    if (!f) return
    try {
      const txt = await f.text()
      const j = JSON.parse(txt)
      setSwagger?.(j)
      appendLog('Loaded swagger from uploaded file')
    } catch (e:any) { appendLog('Failed to load swagger file: ' + (e?.message || e)) }
  }

  async function handleTestRunner() {
    setTestRunning(true)
    try {
      const res = await checkRunnerHealth(settings.runnerUrl)
      if (res?.ok) { setRunnerStatus('ok'); appendLog('Runner OK') } else { setRunnerStatus('down'); appendLog('Runner not reachable: ' + JSON.stringify(res)) }
    } catch (e:any) { setRunnerStatus('error'); appendLog('Runner test error: ' + (e?.message || e)) }
    setTestRunning(false)
  }

  async function handleRunGenerator() {
    // use configured scriptPath and outputPath to build a create_screen.sh invocation
    const appArg = 'hr'
    const moduleArg = 'HR_SYSTEM'
    const screenArg = 'TEST_SCREEN'
    const typeArg = 'both'
    const script = settings.scriptPath || './create_screen.sh'
    const cmd = [script, appArg, moduleArg, screenArg, typeArg, settings.extraArgs || ''].join(' ').trim()
    appendLog('Running: ' + cmd)
    try {
      const res = await runCommand(cmd, { runnerUrl: settings.runnerUrl })
      appendLog('Runner output: ' + JSON.stringify(res).slice(0,400))
    } catch (e:any) { appendLog('Runner error: ' + (e?.message || e)) }
  }

  return (
    <div className="page settings-page">
      <h2>تهيئة المشروع</h2>
      <p>هنا يمكنك رفع Swagger، ضبط مسار السكربت، مسار الإخراج، وتهيئة الراْنر.</p>

      <section style={{marginTop:12}}>
        <label>مسار Swagger / رابط (مثال: ./swagger.json)</label>
        <div style={{display:'flex',gap:8,alignItems:'center'}}>
          <input style={{flex:1}} value={settings.swaggerPath||''} onChange={e=>updateField('swaggerPath', e.target.value)} placeholder="./swagger.json or https://.../swagger.json" />
          <button className="btn btn-secondary" onClick={() => { if (settings.swaggerPath) { loadSwagger(settings.swaggerPath).then((j:any)=>{ setSwagger?.(j); appendLog('Loaded swagger from path') }).catch((e:any)=> appendLog('Failed to load swagger: ' + (e?.message || e))) } else { appendLog('No swaggerPath set') } }}>تحميل</button>
          <input type="file" accept=".json" onChange={e=> handleUploadSwaggerFile(e.target.files?.[0] || null)} />
        </div>
      </section>

      <section style={{marginTop:12}}>
        <label>مسار السكربت (create_screen.sh)</label>
        <input style={{width:'100%'}} value={settings.scriptPath||''} onChange={e=>updateField('scriptPath', e.target.value)} placeholder="./create_screen.sh" />
      </section>

      <section style={{marginTop:12}}>
        <label>مسار المشروع الهدف (مكان إنشاء الملفات)</label>
        <input style={{width:'100%'}} value={settings.outputPath||''} onChange={e=>updateField('outputPath', e.target.value)} placeholder="/home/frappe/Public/falakErp/jamal/app" />
      </section>

      <section style={{marginTop:12}}>
        <label>Runner URL (لتشغيل الأوامر عبر خدمة)</label>
        <div style={{display:'flex',gap:8}}>
          <input style={{flex:1}} value={settings.runnerUrl||''} onChange={e=>updateField('runnerUrl', e.target.value)} placeholder="http://localhost:3000" />
          <button className="btn btn-secondary" onClick={handleTestRunner} disabled={testRunning}>{testRunning? 'جارٍ...' : 'اختبار'}</button>
        </div>
        <div style={{marginTop:8}}>Runner status: <strong>{runnerStatus}</strong></div>
      </section>

      <section style={{marginTop:12}}>
        <label>أرجومنت إضافية للسكريبت (اختياري)</label>
        <input style={{width:'100%'}} value={settings.extraArgs||''} onChange={e=>updateField('extraArgs', e.target.value)} placeholder='--clean --verbose' />
      </section>

      <div style={{marginTop:12,display:'flex',gap:8}}>
        <button className="btn btn-primary" onClick={handleSave}>حفظ الإعدادات</button>
        <button className="btn btn-secondary" onClick={() => { settingsStore.clearSettings(); setSettings({}); appendLog('Settings cleared') }}>مسح</button>
        <button className="btn btn-success" onClick={handleRunGenerator}>تشغيل المولد (باستخدام الإعدادات)</button>
      </div>
    </div>
  )
}

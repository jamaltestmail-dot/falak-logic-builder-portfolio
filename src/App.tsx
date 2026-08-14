import React, { useEffect, useState } from 'react'
import { loadSwagger } from './services/swagger'
import { exportAllMetadata, importAllMetadata } from './services/metadataStore'
import { loadMetadata } from './services/metadataStore'
import { runCommand } from './services/runner'
import GeneratorPanel from './components/GeneratorPanel'
import ScreenCard from './components/ScreenCard'
import Header from './components/Header'
import Sidebar from './components/Sidebar'
import Notifications from './components/Notifications'
import ProgressModal from './components/ProgressModal'
import ScreenDetailsModal from './components/ScreenDetailsModal'
import ModulesManager from './components/ModulesManager'
import ScreensManager from './components/ScreensManager'
import OperationsViewer from './components/OperationsViewer'
import FieldsAnalyzer from './components/FieldsAnalyzer'
import SettingsPanel from './components/SettingsPanel'

export default function App() {
  const [swagger, setSwagger] = useState<any | null>(null)
  const [modulesData, setModulesData] = useState<any[]>([])
  const [screensData, setScreensData] = useState<any[]>([])
  const [page, setPage] = useState<string>('modules-manager')

  // UI state
  const [searchTerm, setSearchTerm] = useState('')
  const [moduleFilter, setModuleFilter] = useState('all')
  const [screenFilter, setScreenFilter] = useState('all')

  // Modals / progress
  const [progressOpen, setProgressOpen] = useState(false)
  const [progressLog, setProgressLog] = useState<string[]>([])
  const [progressCurrent, setProgressCurrent] = useState('')
  const [progressPercent, setProgressPercent] = useState(0)
  const [progressTotal, setProgressTotal] = useState(0)
  const [progressCompleted, setProgressCompleted] = useState(0)

  const [detailsModal, setDetailsModal] = useState<any | null>(null)
  const [notifications, setNotifications] = useState<Array<{id:number,text:string}>>([])
  const [showControls, setShowControls] = useState(false)
  const [expandedModules, setExpandedModules] = useState<Set<string>>(new Set())

  useEffect(() => { loadDefaultSwagger() }, [])
  const [selectedScreens, setSelectedScreens] = useState<Set<string>>(new Set())

  async function loadDefaultSwagger() {
    try {
      const data = await loadSwagger('./swagger.json')
      setSwagger(data)
      const { modules, screens } = parseSwaggerData(data)
      setModulesData(modules)
      setScreensData(screens)
    } catch (err: any) {
      appendLog('خطأ في تحميل Swagger: ' + (err?.message || err))
    }
  }

  useEffect(() => {
    function onCreate(e: any) {
      const { module, screen } = e.detail || {}
      console.debug('App received create-screen event', { module, screen })
      if (!module || !screen) return
      createSingleScreen(module, screen)
    }
    function onGenerate(e: any) {
      const { module, screen } = e.detail || {}
      console.debug('App received generate-screen event', { module, screen })
      if (!module || !screen) return
      generateScreenCode(module, screen)
    }
    function onView(e: any) {
      const { module, screen } = e.detail || {}
      if (!module || !screen) return
      const s = screensData.find((x: any) => x.module === module && x.name === screen)
      setDetailsModal(s || { module, name: screen })
    }

    function onToggleSelect(e: any) {
      const { module, screen, checked } = e.detail || {}
      if (!module || !screen) return
      const key = `${module}::${screen}`
      setSelectedScreens(prev => {
        const copy = new Set(Array.from(prev))
        if (checked) copy.add(key); else copy.delete(key)
        return copy
      })
    }

    window.addEventListener('create-screen', onCreate)
    window.addEventListener('generate-screen', onGenerate)
    window.addEventListener('view-screen-details', onView)
    window.addEventListener('toggle-screen-select', onToggleSelect)
    return () => {
      window.removeEventListener('create-screen', onCreate)
      window.removeEventListener('generate-screen', onGenerate)
      window.removeEventListener('view-screen-details', onView)
      window.removeEventListener('toggle-screen-select', onToggleSelect)
    }
  }, [screensData])

  // expose a small notification helper similar to the original HTML
  useEffect(() => {
    // structured notification helper with auto-dismiss
    (window as any).showNotification = (msg: string, opts: { ttlMs?: number } = {}) => {
      const id = Date.now() + Math.floor(Math.random()*9999)
      setNotifications(prev => {
        const next = [{ id, text: String(msg) }, ...prev].slice(0, 6)
        return next
      })
      const ttl = opts.ttlMs || 4500
      setTimeout(() => {
        try { setNotifications(prev => prev.filter(n => n.id !== id)) } catch (e) {}
      }, ttl)
      return id
    }
    return () => { (window as any).showNotification = undefined }
  }, [])

  function appendLog(msg: string) {
    setProgressLog(prev => [...prev, `${new Date().toLocaleTimeString()}: ${msg}`])
    // also create a short notification for important actions (non-blocking)
    try { (window as any).showNotification?.(msg) } catch {}
  }

  // Pages
  function showPage(p: typeof page) { setPage(p) }

  // Module tree actions
  function expandAllModules() {
    // expand all modules visually
    try {
      const all = new Set(modulesData.map((m:any) => m.name))
      setExpandedModules(all)
    } catch (e) {}
    appendLog('توسيع جميع الموديولات (visual only)')
  }
  function collapseAllModules() { appendLog('طي الجميع (visual only)') }

  function collapseAllModulesReal() {
    setExpandedModules(new Set())
    appendLog('طي الجميع (visual only)')
  }

  function toggleModule(name: string) {
    setExpandedModules(prev => {
      const copy = new Set(Array.from(prev))
      if (copy.has(name)) copy.delete(name); else copy.add(name)
      return copy
    })
  }

  // Create/generate helpers
  async function createSingleScreen(moduleName: string, screenName: string) {
    showProgressModal()
    updateProgress(0, `بناء أمر إنشاء الشاشة ${screenName}...`, 1, 0)
    const cmd = buildCommandFor(moduleName, screenName)
    appendLog('Executing: ' + cmd)
    try {
      const meta = loadMetadata(`${moduleName}::${screenName}`)
      const res = await runCommand(cmd, { metadata: meta }).catch((e:any)=> { appendLog('Runner failed: ' + e?.message); return null })
      if (res && res.output) appendLog('Output: ' + String(res.output).slice(0,2000))
      // mark as created locally
      setScreensData(prev => prev.map(s => s.module === moduleName && s.name === screenName ? ({ ...s, isCreated: true }) : s))
      updateProgress(100, `تم تنفيذ أمر إنشاء ${screenName} (راجع السجل).`, 1, 1)
      setTimeout(() => { closeProgressModal(); appendLog('تم إنشاء الشاشة/تم تحميل السكربت') }, 600)
    } catch (err:any) {
      appendLog('خطأ في createSingleScreen: ' + (err?.message || err))
      updateProgress(100, `فشل تنفيذ الأمر: ${err?.message || err}`, 1, 0)
      setTimeout(() => closeProgressModal(), 800)
    }
  }

  function buildCommandFor(moduleName: string, screenName: string) {
    const app = 'hr'
    const type = 'both'
    return ['./create_screen.sh', app, moduleName, screenName, type].join(' ')
  }

  // Bulk actions
  async function createSelectedScreens() {
    if (selectedScreens.size === 0) return appendLog('لا توجد شاشات محددة')
    showProgressModal()
    let i = 0
    for (const key of Array.from(selectedScreens)) {
      const [moduleName, screenName] = key.split('::')
      updateProgress(Math.round((i / selectedScreens.size) * 100), `تشغيل ${screenName}`, selectedScreens.size, i)
      const cmd = buildCommandFor(moduleName, screenName)
      appendLog('Executing: ' + cmd)
      try {
        const meta = loadMetadata(`${moduleName}::${screenName}`)
        await runCommand(cmd, { metadata: meta }).catch(e=> { appendLog('Runner failed: ' + e?.message); return null })
      } catch(err:any) { appendLog('Error: ' + (err?.message || err)) }
      // mark as created locally
      setScreensData(prev => prev.map(s => s.module === moduleName && s.name === screenName ? ({ ...s, isCreated: true }) : s))
      i++
    }
    updateProgress(100, 'اكتمل الإنشاء', selectedScreens.size, selectedScreens.size)
    setTimeout(() => closeProgressModal(), 800)
  }

  async function generateSelectedScreens() {
    if (selectedScreens.size === 0) return appendLog('لا توجد شاشات محددة')
    for (const key of Array.from(selectedScreens)) {
      const [moduleName, screenName] = key.split('::')
      generateScreenCode(moduleName, screenName)
    }
  }

  function showProgressModal() { setProgressOpen(true); setProgressLog([]); setProgressPercent(0); setProgressCurrent('جاري التحضير...') }
  function closeProgressModal() { setProgressOpen(false) }
  function updateProgress(perc: number, operation: string, total = 1, completed = 0) {
    setProgressPercent(Math.max(0, Math.min(100, Math.round(perc))))
    setProgressCurrent(operation)
    setProgressTotal(total)
    setProgressCompleted(completed)
    appendLog(operation)
  }

  async function generateScreenCode(moduleName: string, screenName: string) {
    appendLog(`Attempting to execute generated command for ${moduleName}/${screenName}`)
    const cmd = buildCommandFor(moduleName, screenName)
    // prefer to run via runner
    try {
      const res = await runCommand(cmd)
      appendLog('Runner response: ' + (res?.output || JSON.stringify(res)))
    } catch (err:any) {
      appendLog('Runner failed: ' + (err?.message || err))
    }
  }

  // Filtering helpers (simple client-side filtering)
  function filteredModules() {
    const term = searchTerm.trim().toLowerCase()
    return modulesData.filter(m => {
      if (term && !m.name.toLowerCase().includes(term)) return false
      if (moduleFilter === 'has-screens' && (!m.screens || m.screens.length === 0)) return false
      if (moduleFilter === 'created' && !m.screens.some((s:any)=>s.isCreated)) return false
      if (moduleFilter === 'not-created' && !m.screens.some((s:any)=>!s.isCreated)) return false
      return true
    })
  }

  function renderModuleItem(mod: any) {
    const expanded = expandedModules.has(mod.name)
    return (
      <div className="module-item" key={mod.name} data-module={mod.name}>
        <div className={`module-header ${expanded ? 'expanded' : ''}`}>
          <div className="module-info" style={{cursor:'pointer'}} onClick={() => toggleModule(mod.name)}>
            <div className="module-icon">📁</div>
            <div className="module-details">
              <div className="module-name">{mod.name}</div>
              <div className="module-stats">{mod.totalScreens || mod.screens.length} شاشة • {mod.totalOperations} عملية</div>
            </div>
          </div>
          <div className="module-actions">
            <button className="action-btn" onClick={(e) => { e.stopPropagation(); appendLog('createModuleScreens ' + mod.name) }} title="إنشاء جميع شاشات الموديول">⚡</button>
            <button className="action-btn" onClick={(e) => { e.stopPropagation(); appendLog('exportModule ' + mod.name) }} title="تصدير الموديول">📤</button>
            <button className="action-btn" onClick={(e) => { e.stopPropagation(); appendLog('analyzeModule ' + mod.name) }} title="تحليل الموديول">🔍</button>
            <button className="action-btn" onClick={(e) => { e.stopPropagation(); toggleModule(mod.name) }} title={expanded ? 'طي الموديول' : 'توسيع الموديول'}>{expanded ? '⬆️' : '⬇️'}</button>
          </div>
        </div>
        <div className={`module-content ${expanded ? 'expanded' : ''}`}>
          <div className="screens-grid">
            {mod.screens.map((s: any) => <ScreenCard key={`${mod.name}-${s.name}`} screen={s} modulesData={modulesData} />)}
          </div>
        </div>
      </div>
    )
  }

  return (
    <div className="dashboard-container">
      <Header
        onUploadClick={() => {
          const input = document.createElement('input'); input.type='file'; input.accept='.json'; input.onchange = (e:any) => {
            const f = e.target.files?.[0]; if (f) { f.text().then((t:string)=>{
              try{ const j = JSON.parse(t); setSwagger(j); try { const {modules,screens} = parseSwaggerData(j); setModulesData(modules); setScreensData(screens); appendLog('Swagger loaded from file') } catch(err:any) { appendLog('خطأ في تحميل Swagger: ' + (err?.message || err)); } }catch(e){ appendLog('Invalid JSON') }
            }) }
          }; input.click();
        }}
        onOpenSettings={() => setShowControls(true)}
        notificationsCount={notifications.length}
      />

      <Sidebar page={page} showPage={showPage} modulesCount={modulesData.length} screensCount={screensData.length} />

      <main className="main-content" id="main-content">
        {page === 'modules-manager' && (
          <ModulesManager
            modulesData={modulesData}
            filteredModules={() => filteredModules()}
            expandedModules={expandedModules}
            toggleModule={toggleModule}
            expandAllModules={expandAllModules}
            collapseAllModulesReal={collapseAllModulesReal}
            appendLog={appendLog}
            selectedScreens={selectedScreens}
            createSelectedScreens={createSelectedScreens}
            generateSelectedScreens={generateSelectedScreens}
            loadDefaultSwagger={loadDefaultSwagger}
            searchTerm={searchTerm}
            setSearchTerm={setSearchTerm}
            moduleFilter={moduleFilter}
            setModuleFilter={setModuleFilter}
          />
        )}

        {page === 'screens-manager' && (
          <ScreensManager
            screensData={screensData}
            modulesData={modulesData}
            createSelectedScreens={createSelectedScreens}
            generateSelectedScreens={generateSelectedScreens}
            searchTerm={searchTerm}
            setSearchTerm={setSearchTerm}
            screenFilter={screenFilter}
            setScreenFilter={setScreenFilter}
          />
        )}

        {page === 'dashboard' && (
          <div id="dashboard-page" className="page"><h2>لوحة الرئيسية</h2><p>ملخص سريع</p></div>
        )}

        {page === 'operations-viewer' && <OperationsViewer modulesData={modulesData} />}
        {page === 'fields-analyzer' && <FieldsAnalyzer screensData={screensData} />}
        {page === 'settings' && (
          <SettingsPanel
            swagger={swagger}
            setSwagger={setSwagger}
            loadDefaultSwagger={loadDefaultSwagger}
            appendLog={appendLog}
          />
        )}
      </main>

      {/* Controls Panel (from original HTML a side panel) */}
      {showControls ? <div className={`controls-panel open`}><div className="controls-header"><strong>الإعدادات</strong><div style={{float:'left'}}><button className="btn btn-secondary" onClick={() => setShowControls(false)}>إغلاق</button></div></div><div className="controls-content"><p>لوحة إعدادات سريعة — يمكنك توسيعها هنا.</p><div style={{marginTop:12}}><button className="btn btn-primary" onClick={() => { localStorage.removeItem('runnerUrl'); appendLog('Runner URL cleared') }}>مسح Runner URL</button></div></div></div> : null}
      {showControls ? <div className={`controls-panel open`}><div className="controls-header"><strong>الإعدادات</strong><div style={{float:'left'}}><button className="btn btn-secondary" onClick={() => setShowControls(false)}>إغلاق</button></div></div><div className="controls-content"><p>لوحة إعدادات سريعة — يمكنك توسيعها هنا.</p><div style={{marginTop:12,display:'flex',gap:8}}>
            <button className="btn btn-primary" onClick={() => { localStorage.removeItem('runnerUrl'); appendLog('Runner URL cleared') }}>مسح Runner URL</button>
            <button className="btn btn-secondary" onClick={() => {
              try {
                const data = exportAllMetadata()
                const blob = new Blob([JSON.stringify(data, null, 2)], { type: 'application/json' })
                const url = URL.createObjectURL(blob)
                const a = document.createElement('a'); a.href = url; a.download = 'screen-metadata.json'; document.body.appendChild(a); a.click(); a.remove(); URL.revokeObjectURL(url)
                appendLog('Exported metadata')
              } catch (e) { appendLog('Export failed: ' + e?.message || e) }
            }}>تصدير الميتاداتا</button>
            <button className="btn btn-secondary" onClick={() => {
              const input = document.createElement('input'); input.type = 'file'; input.accept = '.json'; input.onchange = (ev:any) => {
                const f = ev.target.files?.[0]; if (!f) return; f.text().then((t:string)=>{
                  try { const j = JSON.parse(t); importAllMetadata(j); appendLog('Imported metadata'); loadDefaultSwagger() } catch (err:any) { appendLog('Import failed: ' + (err?.message || err)) }
                })
              }; input.click()
            }}>استيراد ميتاداتا</button>
          </div></div></div> : null}

      <Notifications notifications={notifications} dismiss={(id:number) => setNotifications(prev => prev.filter(x => x.id !== id))} />

      <ProgressModal open={progressOpen} current={progressCurrent} percent={progressPercent} total={progressTotal} completed={progressCompleted} log={progressLog} onClose={() => setProgressOpen(false)} />

      <ScreenDetailsModal details={detailsModal} onClose={() => setDetailsModal(null)} onGenerate={generateScreenCode} onCreate={createSingleScreen} />
    </div>
  )
}

/* ------------------ Parsing helpers (ported from poe-preview.html) ------------------ */

function parseSwaggerData(swaggerData: any) {
  const modules = new Map<string, any>()

  if (!swaggerData || !swaggerData.paths) return { modules: [], screens: [] }

  Object.entries(swaggerData.paths).forEach(([path, methods]: any) => {
    const pathParts = (path as string).split('/').filter(Boolean)
    if (pathParts.length < 3) return
    const moduleName = pathParts[2]
    const operationName = pathParts[3]
    const screenName = extractScreenName(operationName)
    if (!screenName) return

    if (!modules.has(moduleName)) {
      modules.set(moduleName, { name: moduleName, screens: new Map(), totalOperations: 0, description: `موديول ${moduleName}` })
    }

    const module = modules.get(moduleName)
    if (!module.screens.has(screenName)) {
      // add a processedSchemas set to avoid infinite recursion / repeated work
      module.screens.set(screenName, { name: screenName, module: moduleName, operations: new Map(), fields: new Map(), schemas: new Set(), processedSchemas: new Set(), isCreated: false, description: `شاشة ${screenName} في موديول ${moduleName}` })
    }

    const screen = module.screens.get(screenName)

    Object.entries(methods).forEach(([httpMethod, operation]: any) => {
      const operationId = operation.operationId || `${httpMethod}_${operationName}`
      screen.operations.set(operationId, { method: httpMethod.toUpperCase(), path, operationId, summary: operation.summary || '', description: operation.description || '', parameters: operation.parameters || [], requestBody: operation.requestBody || null, responses: operation.responses || {}, tags: operation.tags || [] })
      module.totalOperations++
    })

    // extract fields (protected against cycles / deep recursion)
    try {
      extractFieldsFromOperation(methods, screen, swaggerData)
    } catch (err) {
      // if parsing blows the stack or fails, add a marker schema so UI still shows the screen
      try { screen.fields.set('__parse_error__', { name: '__parse_error__', type: 'error', description: 'Failed to fully parse schema' }) } catch {}
    }
  })

  const modulesArr = Array.from(modules.values()).map((m: any) => ({ ...m, screens: Array.from(m.screens.values()), totalScreens: m.screens.size }))
  const screens = modulesArr.flatMap((m: any) => m.screens)
  // attach saved metadata to fields when available
  try {
    screens.forEach((s: any) => {
      const key = `${s.module}::${s.name}`
      const meta = loadMetadata(key) || {}
      try {
        if (s.fields && s.fields instanceof Map) {
          s.fields.forEach((val: any, name: string) => {
            const stored = meta[name] || {}
            const defaultMeta = { label: name, visible: true, required: !!val.required, widgetType: 'text', dependencies: [], formula: null, options: [] }
            const merged = { ...defaultMeta, ...stored }
            // If field has enum values from swagger and stored metadata has no options, prefer swagger enum
            if (val && Array.isArray(val.enum) && val.enum.length > 0) {
              if (!merged.options || merged.options.length === 0) {
                merged.options = val.enum
              }
              // if widgetType not explicitly set, or is the default 'text', prefer select when options exist
              if (!stored.widgetType || stored.widgetType === 'text') merged.widgetType = 'select'
            }
            val.meta = merged
          })
        }
      } catch (e) {}
    })
  } catch (e) {}

  return { modules: modulesArr, screens }
}

function extractScreenName(operationName: string) {
  if (!operationName) return null
  const patterns = [/^(Create|Update|Delete|GetAll|GetById|GetPage)(.+)$/,/^(.+)(Create|Update|Delete|GetAll|GetById|GetPage)$/,/^Get(.+)ById$/,/^Get(.+)All$/]
  for (const p of patterns) {
    const match = operationName.match(p)
    if (match) {
      const screenName = match[2] || match[1]
      if (screenName && screenName.length > 1) return screenName.toUpperCase()
    }
  }
  return null
}

function extractFieldsFromOperation(methods: any, screen: any, swaggerData: any) {
  Object.values(methods).forEach((operation: any) => {
    if (operation.requestBody && operation.requestBody.content) {
      Object.values(operation.requestBody.content).forEach((content: any) => {
        const schema = content.schema
        if (!schema) return
        // direct $ref
        if (schema['$ref']) {
          const schemaName = schema['$ref'].split('/').pop()
          screen.schemas.add(schemaName)
          extractFieldsFromSchema(schemaName, screen, swaggerData)
          return
        }
        // wrapper object like { Data: { $ref: '#/components/schemas/X' } }
        if (schema.properties && schema.properties.Data && schema.properties.Data['$ref']) {
          const inner = schema.properties.Data['$ref'].split('/').pop()
          screen.schemas.add(inner)
          extractFieldsFromSchema(inner, screen, swaggerData)
          return
        }
        // array wrapper
        if (schema.items && schema.items['$ref']) {
          const inner = schema.items['$ref'].split('/').pop()
          screen.schemas.add(inner)
          extractFieldsFromSchema(inner, screen, swaggerData)
          return
        }
      })
    }
    if (operation.responses) {
      Object.values(operation.responses).forEach((response: any) => {
        if (response.content) {
          Object.values(response.content).forEach((content: any) => {
            const schema = content.schema
            if (!schema) return
            if (schema['$ref']) {
              const schemaName = schema['$ref'].split('/').pop()
              screen.schemas.add(schemaName)
              extractFieldsFromSchema(schemaName, screen, swaggerData)
              return
            }
            if (schema.properties && schema.properties.Data && schema.properties.Data['$ref']) {
              const inner = schema.properties.Data['$ref'].split('/').pop()
              screen.schemas.add(inner)
              extractFieldsFromSchema(inner, screen, swaggerData)
              return
            }
            if (schema.items && schema.items['$ref']) {
              const inner = schema.items['$ref'].split('/').pop()
              screen.schemas.add(inner)
              extractFieldsFromSchema(inner, screen, swaggerData)
              return
            }
          })
        }
      })
    }
    if (operation.parameters) {
      operation.parameters.forEach((param: any) => {
        if (param.schema) {
          screen.fields.set(param.name, { name: param.name, type: param.schema.type || 'string', format: param.schema.format || '', required: param.required || false, description: param.description || '', enum: param.schema.enum || null, isForeignKey: false, source: 'parameter' })
        }
      })
    }
  })
}

function extractFieldsFromSchema(schemaName: string, screen: any, swaggerData: any, depth = 0) {
  const MAX_DEPTH = 60
  if (depth > MAX_DEPTH) return
  if (!swaggerData.components || !swaggerData.components.schemas) return
  const schema = swaggerData.components.schemas[schemaName]
  if (!schema) return

  // protect against cycles and repeated work per-screen
  try {
    if (!screen.processedSchemas) screen.processedSchemas = new Set()
    if (screen.processedSchemas.has(schemaName)) return
    screen.processedSchemas.add(schemaName)
  } catch (e) { /* ignore */ }

  // If this schema wraps another schema under Data or Items, unwrap and recurse
  if (schema.properties && schema.properties.Data && schema.properties.Data['$ref']) {
    const inner = schema.properties.Data['$ref'].split('/').pop()
    extractFieldsFromSchema(inner, screen, swaggerData, depth + 1)
    return
  }
  if (schema.properties && schema.properties.Items && schema.properties.Items['$ref']) {
    const inner = schema.properties.Items['$ref'].split('/').pop()
    extractFieldsFromSchema(inner, screen, swaggerData, depth + 1)
    return
  }

  if (!schema.properties) {
    if (schema.allOf) {
      schema.allOf.forEach((subSchema: any) => {
        if (subSchema['$ref']) {
          const subSchemaName = subSchema['$ref'].split('/').pop()
          extractFieldsFromSchema(subSchemaName, screen, swaggerData, depth + 1)
        }
      })
    }
    return
  }

  Object.entries(schema.properties).forEach(([fieldName, fieldDef]: any) => {
    // If this property references another schema, try to resolve enums or primitive typed refs
    if (fieldDef && fieldDef['$ref']) {
      const refName = fieldDef['$ref'].split('/').pop()
      const refSchema = swaggerData.components.schemas?.[refName]
      // if referenced schema is an enum (root enum array), add the field with enum values
      if (refSchema && Array.isArray(refSchema.enum) && refSchema.enum.length > 0) {
        screen.fields.set(fieldName, {
          name: fieldName,
          type: 'string',
          format: '',
          required: schema.required && schema.required.includes(fieldName),
          description: fieldDef?.description || refSchema?.description || '',
          enum: refSchema.enum,
          isForeignKey: fieldName.endsWith('_Id') || (fieldName.endsWith('Id') && fieldName !== 'Id'),
          foreignKeyTable: fieldName.endsWith('_Id') ? fieldName.replace(/(_Id|Id)$/, '') : null,
          source: 'schema'
        })
        return
      }
      // if referenced schema is a simple typed schema, use its type
      if (refSchema && refSchema.type) {
        screen.fields.set(fieldName, {
          name: fieldName,
          type: refSchema.type,
          format: refSchema.format || '',
          required: schema.required && schema.required.includes(fieldName),
          description: fieldDef?.description || refSchema?.description || '',
          enum: refSchema.enum || null,
          isForeignKey: fieldName.endsWith('_Id') || (fieldName.endsWith('Id') && fieldName !== 'Id'),
          foreignKeyTable: fieldName.endsWith('_Id') ? fieldName.replace(/(_Id|Id)$/, '') : null,
          source: 'schema-ref'
        })
        return
      }
      // otherwise recurse into referenced schema
      extractFieldsFromSchema(refName, screen, swaggerData, depth + 1)
      return
    }

    // If this property is an array with items.$ref, try to resolve enum/primitive or recurse
    if (fieldDef && fieldDef.items && fieldDef.items['$ref']) {
      const refName = fieldDef.items['$ref'].split('/').pop()
      const refSchema = swaggerData.components.schemas?.[refName]
      if (refSchema && Array.isArray(refSchema.enum) && refSchema.enum.length > 0) {
        screen.fields.set(fieldName, {
          name: fieldName,
          type: 'array',
          format: '',
          required: schema.required && schema.required.includes(fieldName),
          description: fieldDef?.description || refSchema?.description || '',
          enum: refSchema.enum,
          isForeignKey: false,
          foreignKeyTable: null,
          source: 'schema-items-enum'
        })
        return
      }
      if (refSchema && refSchema.type) {
        screen.fields.set(fieldName, {
          name: fieldName,
          type: `array<${refSchema.type}>`,
          format: '',
          required: schema.required && schema.required.includes(fieldName),
          description: fieldDef?.description || refSchema?.description || '',
          enum: refSchema.enum || null,
          isForeignKey: false,
          foreignKeyTable: null,
          source: 'schema-items-ref'
        })
        return
      }
      extractFieldsFromSchema(refName, screen, swaggerData, depth + 1)
      return
    }

    // Ignore common wrapper/system fields
    if (['Status', 'Title', 'MessageKey', 'ErrorKeys', 'Items'].includes(fieldName)) return

    const isForeignKey = fieldName.endsWith('_Id') || (fieldName.endsWith('Id') && fieldName !== 'Id')

    try {
      screen.fields.set(fieldName, {
        name: fieldName,
        type: fieldDef?.type || 'string',
        format: fieldDef?.format || '',
        required: schema.required && schema.required.includes(fieldName),
        description: fieldDef?.description || '',
        enum: fieldDef?.enum || null,
        isForeignKey: isForeignKey,
        foreignKeyTable: isForeignKey ? fieldName.replace(/(_Id|Id)$/, '') : null,
        source: 'schema'
      })
    } catch (e) { /* ignore failures adding fields */ }
  })

  if (schema.allOf) {
    schema.allOf.forEach((subSchema: any) => {
      if (subSchema['$ref']) {
        const subSchemaName = subSchema['$ref'].split('/').pop()
        extractFieldsFromSchema(subSchemaName, screen, swaggerData, depth + 1)
      }
    })
  }
}


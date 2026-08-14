import React from 'react'

export default function ScreenCard({ screen, modulesData }: any) {
  const fieldsList = Array.from(screen.fields.values())
  const operationsList = Array.from(screen.operations.values())
  const foreignKeyFields = fieldsList.filter((f: any) => f.isForeignKey)
  const requiredFields = fieldsList.filter((f: any) => f.required)

  function onCreate() {
    // dispatch global event handled by GeneratorPanel / App via DOM CustomEvent (simple decoupling)
    console.debug('ScreenCard dispatching create-screen', { module: screen.module, screen: screen.name })
    window.dispatchEvent(new CustomEvent('create-screen', { detail: { module: screen.module, screen: screen.name } }))
  }

  function onSelectChanged(e: React.ChangeEvent<HTMLInputElement>) {
    window.dispatchEvent(new CustomEvent('toggle-screen-select', { detail: { module: screen.module, screen: screen.name, checked: e.target.checked } }))
  }

  function onView() {
    window.dispatchEvent(new CustomEvent('view-screen-details', { detail: { module: screen.module, screen: screen.name } }))
  }

  function onGenerate() {
    window.dispatchEvent(new CustomEvent('generate-screen', { detail: { module: screen.module, screen: screen.name } }))
  }

  return (
    <div className="screen-card">
      <div className="screen-header">
          <div style={{display:'flex',alignItems:'center',gap:8}}>
            <input type="checkbox" onChange={onSelectChanged} aria-label={`select-${screen.module}-${screen.name}`} />
            <div className="screen-title">📄 {screen.name}
          <div className={`screen-status ${screen.isCreated ? 'created' : 'not-created'}`}>{screen.isCreated ? '✅ منشأة' : '❌ غير منشأة'}</div>
            </div>
          </div>
        <div className="screen-description">{screen.description}</div>
        <div className="screen-actions">
          <button className="btn btn-success" onClick={onCreate}>➕ {screen.isCreated ? 'منشأة' : 'إنشاء'}</button>
          <button className="btn btn-primary" onClick={onView}>👁️ تفاصيل</button>
          <button className="btn btn-secondary" onClick={onGenerate}>💻 كود</button>
        </div>
      </div>

      <div className="operations-section">
        <div className="section-title">⚡ العمليات ({operationsList.length})</div>
        <div className="operations-list">{operationsList.map((op: any, idx: number) => <span key={idx} className={`operation-tag ${op.method.toLowerCase()}`}>{op.method}</span>)}</div>
      </div>

      <div className="fields-section">
        <div className="section-title">🔧 الحقول ({fieldsList.length})
          {foreignKeyFields.length > 0 ? ` • ${foreignKeyFields.length} FK` : ''}
          {requiredFields.length > 0 ? ` • ${requiredFields.length} مطلوب` : ''}
        </div>
        <div className="fields-list">
              {fieldsList.slice(0,6).map((f: any, i: number) => (
                <div key={i} className={`field-item ${f.isForeignKey ? 'foreign-key' : ''} ${f.required ? 'required' : ''}`}>
                  <div className="field-name">{f.name}</div>
                  <div className="field-type">
                    {f.type}{f.format ? ` (${f.format})` : ''}
                    {f.enum && Array.isArray(f.enum) ? (
                      <span className="enum-badge"> • {f.enum.length} option{f.enum.length>1?'s':''}</span>
                    ) : null}
                  </div>
                </div>
              ))}
          {fieldsList.length > 6 ? <div className="field-item more">+{fieldsList.length - 6} حقل آخر</div> : null}
        </div>
      </div>
    </div>
  )
}

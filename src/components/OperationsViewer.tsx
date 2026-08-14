import React from 'react'

export default function OperationsViewer({ modulesData }: any) {
  return (
    <div id="operations-viewer-page" className="page">
      <div className="content-header"><div><h1 className="page-title">عرض العمليات</h1><p className="page-subtitle">قائمة بجميع العمليات المأخوذة من Swagger</p></div></div>
      <div style={{background:'white',padding:12,borderRadius:8,boxShadow:'var(--shadow)'}}>
        {modulesData.length===0 ? <div>لم يتم تحميل Swagger بعد</div> : (
          modulesData.map((m:any) => (
            <div key={m.name} style={{marginBottom:12}}>
              <h3>{m.name} — العمليات ({m.totalOperations || 0})</h3>
              <ul>
                {m.screens.flatMap((s:any) => Array.from(s.operations.values()).map((op:any,idx:number) => <li key={`${m.name}-${s.name}-${idx}`}>{op.method} {op.operationId} — {s.name}</li>))}
              </ul>
            </div>
          ))
        )}
      </div>
    </div>
  )
}

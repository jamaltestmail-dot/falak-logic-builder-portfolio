import React from 'react'

export default function FieldsAnalyzer({ screensData }: any) {
  return (
    <div id="fields-analyzer-page" className="page">
      <div className="content-header"><div><h1 className="page-title">محلل الحقول</h1><p className="page-subtitle">عرض الحقول المستخرجة لكل شاشة</p></div></div>
      <div style={{background:'white',padding:12,borderRadius:8,boxShadow:'var(--shadow)'}}>
        {screensData.length===0 ? <div>لم يتم تحميل Swagger بعد</div> : (
          screensData.map((s:any) => (
            <div key={`${s.module}-${s.name}`} style={{marginBottom:12}}>
              <h3>{s.module} / {s.name}</h3>
              <div style={{display:'flex',flexWrap:'wrap',gap:8}}>
                {Array.from(s.fields.values()).map((f:any,idx:number) => <div key={idx} className="field-item"><div className="field-name">{f.name}</div><div className="field-type">{f.type}</div></div>)}
              </div>
            </div>
          ))
        )}
      </div>
    </div>
  )
}

import React from 'react'

export default function ProgressModal({ open, current, percent, total, completed, log, onClose }: any) {
  return (
    <div className={`modal ${open ? 'open' : ''}`} id="progress-modal">
      <div className="modal-content">
        <div className="modal-header"><h3 className="modal-title">تقدم إنشاء الشاشات</h3></div>
        <div className="modal-body">
          <div className="progress-info">
            <div className="current-operation" id="current-operation">{current}</div>
            <div className="progress-bar" style={{margin:'1rem 0'}}>
              <div className="progress-fill" id="progress-fill" style={{width:`${percent}%`,height:8,background:'#2563eb',borderRadius:4}} />
            </div>
            <div className="progress-stats" id="progress-stats">{completed} / {total} مكتمل</div>
          </div>
          <div className="progress-log" id="progress-log" style={{maxHeight:300,overflowY:'auto',marginTop:12}}>
            {log.map((l:any,i:number)=> <div key={i} style={{padding:'0.25rem 0',borderBottom:'1px solid #e2e8f0'}}>{l}</div>)}
          </div>
        </div>
        <div className="modal-footer">
          <button className="btn btn-secondary" onClick={onClose}>إلغاء</button>
          <button className="btn btn-success" onClick={onClose} style={{display: percent>=100 ? 'inline-flex' : 'none'}}>تم</button>
        </div>
      </div>
    </div>
  )
}

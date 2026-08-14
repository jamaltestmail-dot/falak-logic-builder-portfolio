import React from 'react'

export default function Sidebar({ page, showPage, modulesCount, screensCount }: any) {
  return (
    <nav className="sidebar">
      <div className="nav-section">
        <div className="nav-section-title">اللوحة الرئيسية</div>
        <div className={`nav-item ${page==='dashboard'?'active':''}`} onClick={() => showPage('dashboard')}>
          <span className="nav-icon">📊</span>
          <span>نظرة عامة</span>
        </div>
      </div>

      <div className="nav-section">
        <div className="nav-section-title">إدارة الموديولات والشاشات</div>
        <div className={`nav-item ${page==='modules-manager'?'active':''}`} onClick={() => showPage('modules-manager')}>
          <span className="nav-icon">📁</span>
          <span>إدارة الموديولات</span>
          <span className="badge">{modulesCount}</span>
        </div>
        <div className={`nav-item ${page==='screens-manager'?'active':''}`} onClick={() => showPage('screens-manager')}>
          <span className="nav-icon">📋</span>
          <span>إدارة الشاشات</span>
          <span className="badge">{screensCount}</span>
        </div>
        <div className="nav-item" onClick={() => showPage('operations-viewer')}>
          <span className="nav-icon">⚡</span>
          <span>عرض العمليات</span>
        </div>
        <div className={`nav-item ${page==='settings'?'active':''}`} onClick={() => showPage('settings')}>
          <span className="nav-icon">⚙️</span>
          <span>تهيئة</span>
        </div>
      </div>
    </nav>
  )
}

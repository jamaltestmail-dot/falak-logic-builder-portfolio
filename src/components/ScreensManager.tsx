import React from 'react'
import GeneratorPanel from './GeneratorPanel'
import ScreenCard from './ScreenCard'

export default function ScreensManager({ screensData, modulesData, createSelectedScreens, generateSelectedScreens, searchTerm, setSearchTerm, screenFilter, setScreenFilter }: any) {
  return (
    <div id="screens-manager-page" className="page">
      <div className="content-header"><div><h1 className="page-title">إدارة الشاشات</h1><p className="page-subtitle">عرض مفصل لجميع الشاشات مع العمليات والحقول</p></div></div>

      <div className="search-bar">
        <div className="search-controls">
          <input className="search-input" placeholder="🔍 البحث في الشاشات..." value={searchTerm} onChange={e=>setSearchTerm(e.target.value)} />
          <select className="filter-select" value={screenFilter} onChange={e=>setScreenFilter(e.target.value)}>
            <option value="all">جميع الحالات</option>
            <option value="created">منشأة</option>
            <option value="not-created">غير منشأة</option>
          </select>
        </div>
      </div>

      <div className="search-bar" style={{marginTop:12}}>
        <GeneratorPanel modulesData={modulesData} screensData={screensData} />
      </div>

      <div className="screens-grid" id="screens-grid">
        {screensData.length===0 ? (
          <div className="empty-state"><div className="empty-state-icon">📄</div><h3>لا توجد شاشات</h3><p>قم بتحميل ملف Swagger أولاً</p></div>
        ) : (
          screensData.map((s:any) => (
            <ScreenCard key={`${s.module}-${s.name}`} screen={s} modulesData={modulesData} />
          ))
        )}
      </div>
    </div>
  )
}

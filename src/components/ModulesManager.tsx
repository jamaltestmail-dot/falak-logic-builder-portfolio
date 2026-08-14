import React from 'react'
import ScreenCard from './ScreenCard'

export default function ModulesManager({ modulesData, filteredModules, expandedModules, toggleModule, expandAllModules, collapseAllModulesReal, appendLog, selectedScreens, createSelectedScreens, generateSelectedScreens, loadDefaultSwagger, searchTerm, setSearchTerm, moduleFilter, setModuleFilter }: any) {
  return (
    <div id="modules-manager-page" className="page">
      <div className="content-header"><div><h1 className="page-title">إدارة الموديولات</h1><p className="page-subtitle">عرض وإدارة جميع الموديولات والشاشات من ملف Swagger</p></div></div>

      <div className="quick-stats" id="modules-stats">
        <div className="quick-stat"><div className="quick-stat-value" id="total-modules">{modulesData.length}</div><div className="quick-stat-label">إجمالي الموديولات</div></div>
        <div className="quick-stat"><div className="quick-stat-value" id="total-screens">{filteredModules().flatMap((m:any)=>m.screens).length}</div><div className="quick-stat-label">إجمالي الشاشات</div></div>
        <div className="quick-stat"><div className="quick-stat-value" id="total-operations">{modulesData.reduce((s:any,m:any)=>s+(m.totalOperations||0),0)}</div><div className="quick-stat-label">إجمالي العمليات</div></div>
      </div>

      <div className="search-bar">
        <div className="search-controls">
          <input className="search-input" placeholder="🔍 البحث في الموديولات والشاشات..." value={searchTerm} onChange={e=>setSearchTerm(e.target.value)} />
          <select className="filter-select" value={moduleFilter} onChange={e=>setModuleFilter(e.target.value)}>
            <option value="all">جميع الموديولات</option>
            <option value="has-screens">الموديولات التي تحتوي على شاشات</option>
            <option value="created">الموديولات المنشأة</option>
            <option value="not-created">الموديولات غير المنشأة</option>
          </select>
          <button className="btn btn-primary" onClick={() => loadDefaultSwagger()}>🔄 تحديث</button>
        </div>
      </div>

      <div className="global-controls">
        <div className="expand-collapse-btns"><button className="btn btn-secondary" onClick={expandAllModules}>📂 توسيع الجميع</button><button className="btn btn-secondary" onClick={collapseAllModulesReal}>📁 طي الجميع</button></div>
        <div style={{marginTop:8}}>
          <button className="btn btn-success" onClick={() => appendLog('createAllScreensWizard')}>⚡ إنشاء جميع الشاشات</button>
          <button className="btn btn-primary" onClick={() => createSelectedScreens()}>✅ إنشاء المحدد</button>
          <button className="btn btn-secondary" onClick={() => generateSelectedScreens()}>💻 توليد المحدد</button>
        </div>
      </div>

      <div className="modules-tree" id="modules-tree">
        {modulesData.length===0 ? (
          <div className="empty-state"><div className="empty-state-icon">📁</div><h3>لا توجد موديولات</h3><p>قم بتحميل ملف Swagger لعرض الموديولات</p></div>
        ) : filteredModules().map((mod:any) => (
          <div className="module-item" key={mod.name} data-module={mod.name}>
            <div className={`module-header ${expandedModules.has(mod.name) ? 'expanded' : ''}`}>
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
                <button className="action-btn" onClick={(e) => { e.stopPropagation(); toggleModule(mod.name) }} title={expandedModules.has(mod.name) ? 'طي الموديول' : 'توسيع الموديول'}>{expandedModules.has(mod.name) ? '⬆️' : '⬇️'}</button>
              </div>
            </div>
            <div className={`module-content ${expandedModules.has(mod.name) ? 'expanded' : ''}`}>
              <div className="screens-grid">
                {mod.screens.map((s: any) => <ScreenCard key={`${mod.name}-${s.name}`} screen={s} modulesData={modulesData} />)}
              </div>
            </div>
          </div>
        ))}
      </div>
    </div>
  )
}

import React from 'react'

export default function Header({ onUploadClick, onOpenSettings, notificationsCount }: any) {
  return (
    <header className="header">
      <div className="logo"><span>🚀</span><span>Screen Generator Pro</span></div>
      <div className="header-actions">
        <div className="notification-badge" data-count={notificationsCount} id="notifications-badge"><span>🔔</span></div>
        <button className="btn btn-primary" onClick={onUploadClick}>📁 تحميل Swagger</button>
        <button className="btn btn-secondary" onClick={onOpenSettings}>⚙️ الإعدادات</button>
      </div>
    </header>
  )
}

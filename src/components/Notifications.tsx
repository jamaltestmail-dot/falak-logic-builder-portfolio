import React from 'react'

export default function Notifications({ notifications, dismiss }: any) {
  return (
    <div className="notification-container" aria-live="polite" aria-atomic="true">
      {notifications.map((n: any) => (
        <div key={n.id} className={`notification-toast enter`} role="status">
          <div className="notification-text">{n.text}</div>
          <button className="notification-close" onClick={() => dismiss(n.id)} aria-label="close">✖</button>
        </div>
      ))}
    </div>
  )
}

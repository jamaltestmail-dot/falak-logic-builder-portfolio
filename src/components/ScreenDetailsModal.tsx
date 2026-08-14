import React, { useEffect, useState } from 'react'
import '../styles/field-editor.css'
import FieldEditorModal from './FieldEditorModal'
import { loadMetadata, saveMetadata } from '../services/metadataStore'
import { evaluateFieldVisibility, evaluateFieldEnabled, evaluateFieldValue } from '../utils/fieldEvaluator'

export default function ScreenDetailsModal({ details, onClose, onGenerate, onCreate }: any) {
  const [localDetails, setLocalDetails] = useState<any>(null)
  const [editingField, setEditingField] = useState<string | null>(null)
  const [editingMeta, setEditingMeta] = useState<any>(null)
  const [fieldGroups, setFieldGroups] = useState<Record<string, string[]>>({})
  const [groupingMode, setGroupingMode] = useState(false)
  const [selectedGroup, setSelectedGroup] = useState<string>('')

  useEffect(() => {
    setLocalDetails(details ? JSON.parse(JSON.stringify(details, replacer)) : null)
    loadFieldGroups()
  }, [details])

  // تحميل مجموعات الحقول من التخزين المحلي
  function loadFieldGroups() {
    if (!details) return
    const screenKey = `${details.module}::${details.name}`
    const groups = localStorage.getItem(`fieldGroups_${screenKey}`)
    if (groups) {
      setFieldGroups(JSON.parse(groups))
    }
  }

  // حفظ مجموعات الحقول
  function saveFieldGroups(groups: Record<string, string[]>) {
    if (!details) return
    const screenKey = `${details.module}::${details.name}`
    localStorage.setItem(`fieldGroups_${screenKey}`, JSON.stringify(groups))
    setFieldGroups(groups)
  }

  // إضافة حقل إلى مجموعة
  function addFieldToGroup(fieldName: string, groupName: string) {
    const newGroups = { ...fieldGroups }
    if (!newGroups[groupName]) {
      newGroups[groupName] = []
    }
    if (!newGroups[groupName].includes(fieldName)) {
      newGroups[groupName].push(fieldName)
    }
    saveFieldGroups(newGroups)
  }

  // إزالة حقل من مجموعة
  function removeFieldFromGroup(fieldName: string, groupName: string) {
    const newGroups = { ...fieldGroups }
    if (newGroups[groupName]) {
      newGroups[groupName] = newGroups[groupName].filter(f => f !== fieldName)
      if (newGroups[groupName].length === 0) {
        delete newGroups[groupName]
      }
    }
    saveFieldGroups(newGroups)
  }

  // نقل حقل بين المجموعات
  function moveFieldToGroup(fieldName: string, fromGroup: string, toGroup: string) {
    removeFieldFromGroup(fieldName, fromGroup)
    addFieldToGroup(fieldName, toGroup)
  }

  // إنشاء مجموعة جديدة
  function createNewGroup(groupName: string) {
    if (!groupName.trim()) return
    const newGroups = { ...fieldGroups }
    if (!newGroups[groupName]) {
      newGroups[groupName] = []
    }
    saveFieldGroups(newGroups)
    setSelectedGroup(groupName)
  }

  // حذف مجموعة
  function deleteGroup(groupName: string) {
    const newGroups = { ...fieldGroups }
    delete newGroups[groupName]
    saveFieldGroups(newGroups)
    if (selectedGroup === groupName) {
      setSelectedGroup('')
    }
  }

  // الحصول على مجموعة الحقل
  function getFieldGroup(fieldName: string): string {
    for (const [groupName, fields] of Object.entries(fieldGroups)) {
      if (fields.includes(fieldName)) {
        return groupName
      }
    }
    return ''
  }

  // helper replacer to copy Maps and Sets into plain objects
  function replacer(key: any, value: any) {
    if (value instanceof Map) return Array.from(value.entries())
    if (value instanceof Set) return Array.from(value.values())
    return value
  }

  function openEditorForField(fieldName: string) {
    if (!details) return
    const screenKey = `${details.module}::${details.name}`
    const meta = loadMetadata(screenKey) || {}
    const fieldMeta = meta[fieldName] || {}
    setEditingMeta(fieldMeta)
    setEditingField(fieldName)
  }

  // Preview values state for the whole screen
  const [previewValues, setPreviewValues] = React.useState<Record<string, any>>({})

  function computePreview() {
    if (!details) return []
    const fields = getFilteredFields()
    // build a simple values map starting from previewValues, then evaluate computed fields iteratively
    const values = { ...previewValues }
    // basic iterative evaluation for formulas (max passes)
    for (let pass = 0; pass < 6; pass++) {
      let changed = false
      for (const f of fields) {
        const ff: any = f
        const meta = (ff.meta || {})
        const name = ff.name
        const val = evaluateFieldValue({ ...meta, name }, values)
        if (val !== undefined && values[name] !== val) { values[name] = val; changed = true }
      }
      if (!changed) break
    }
    // now compute final list with visibility/enabled
    return fields.map((f:any) => {
      const ff: any = f
      const meta = (ff.meta || {})
      const name = ff.name
      const value = values[name]
      const visible = evaluateFieldVisibility(meta, values)
      const enabled = evaluateFieldEnabled(meta, values)
      return { name, value, visible, enabled }
    })
  }

  function getFilteredFields() {
    if (!details) return []
    const allFields = Array.from(details.fields?.values?.() || []) as any[]
    const blacklist = new Set(['Data','Items','TotalPages','TotalItems','PageIndex','PageSize','pageIndex','pageSize','search','ids','orders','columns','filters','key','columnOrder','ruleSet','rulesCase','groupName','condition','field','value','operator','entity','isNot'])
    const fields = allFields.filter((f:any) => {
      try {
        if (!f || !f.name) return false
        // Exclude parameters/request helper fields: only keep schema-sourced fields or FK/Id fields
        if (f.source && f.source !== 'schema' && !f.isForeignKey) return false
        // exclude known wrapper/pagination/aux fields
        if (blacklist.has(f.name)) return false
        // keep schema fields and foreign keys and id-like fields
        if (f.source === 'schema') return true
        if (f.isForeignKey) return true
        if (/Id$/.test(f.name)) return true
        return false
      } catch (e) { return false }
    })
    return fields
  }

  // دالة للكشف عن حقول الملفات
  function isFileField(field: any): boolean {
    if (!field) return false
    
    // المؤشر 1: format === 'binary'
    if (field.format === 'binary') return true
    
    // المؤشر 2: fieldName.includes('.file')
    if (field.name && field.name.includes('.file')) return true
    
    // المؤشر 3: fieldName.includes('.path')
    if (field.name && field.name.includes('.path')) return true
    
    // المؤشر 4: array مع reference لنموذج ملفات
    if (field.type === 'array' && 
        (field.items?.$ref?.includes('FileOperationModel') || 
         field.items?.$ref?.includes('File') || 
         field.items?.$ref?.includes('Upload'))) {
      return true
    }
    
    // المؤشر 5: fieldName.includes('.operation')
    if (field.name && field.name.includes('.operation')) return true
    
    // المؤشر 6: fieldName.includes('.index')
    if (field.name && field.name.includes('.index')) return true
    
    return false
  }

  // دالة للكشف عن حقول الـ enum
  function isEnumField(field: any): boolean {
    if (!field) return false
    
    // المؤشر 1: يحتوي على array enum
    if (Array.isArray(field.enum) && field.enum.length > 0) return true
    
    // المؤشر 2: نوع الحقل معروف بأنه قائمة (select)
    if (field.format === 'select' || field.widgetType === 'select') return true
    
    // المؤشر 3: اسم الحقل يشير إلى قائمة
    if (field.name && (
        field.name.includes('Type') ||
        field.name.includes('Status') ||
        field.name.includes('Category') ||
        field.name.includes('List') ||
        field.name.includes('Options') ||
        field.name.includes('Choice') ||
        field.name.includes('Mode') ||
        field.name.includes('Level') ||
        field.name.includes('Gender') ||
        field.name.includes('Country') ||
        field.name.includes('City') ||
        field.name.includes('State') ||
        field.name.includes('Language') ||
        field.name.includes('Currency')
    )) return true
    
    return false
  }

  // دالة للكشف عن حقول الـ Foreign Key (تنتهي بـ _Id فقط)
  function isForeignKeyField(field: any): boolean {
    if (!field) return false
    
    // المؤشر الوحيد: الحقل ينتهي بـ _Id فقط (وليس Id أو _ID)
    if (field.name && field.name.endsWith('_Id')) return true
    
    // المؤشر 2: الحقل محدد كـ Foreign Key في البيانات
    if (field.isForeignKey === true) return true
    
    return false
  }

  // دالة لاستخراج اسم الجدول من اسم حقل الـ FK
  function getForeignKeyTableName(fieldName: string): string {
    if (!fieldName) return ''
    
    // إزالة اللاحقة _Id فقط
    let tableName = fieldName.replace(/_Id$/, '')
    
    // تحويل camelCase أو snake_case إلى كلمات منفصلة
    tableName = tableName
      .replace(/([A-Z])/g, ' $1')
      .replace(/_/g, ' ')
      .trim()
    
    // جعل الحرف الأول كبير
    tableName = tableName.charAt(0).toUpperCase() + tableName.slice(1)
    
    return tableName
  }

  // دالة للحصول على معلومات إضافية عن الحقل
  function getFieldInfo(field: any) {
    const fileField = isFileField(field)
    const enumField = isEnumField(field)
    const foreignKeyField = isForeignKeyField(field)
    const hasEnum = Array.isArray(field.enum) && field.enum.length > 0
    
    // تحديد الأولوية في التلوين (FK أولاً، ثم الملفات، ثم الـ enum)
    let backgroundColor = 'transparent'
    let borderColor = 'transparent'
    let icon = ''
    let label = ''
    let fieldType = 'text' // النوع الافتراضي
    
    if (foreignKeyField) {
      backgroundColor = '#fef7ff'
      borderColor = '#f3e8ff'
      icon = '🔗'
      label = `FK: ${getForeignKeyTableName(field.name)}`
      fieldType = 'foreignkey'
    } else if (fileField) {
      backgroundColor = '#f0f9ff'
      borderColor = '#e0f2fe'
      icon = '📎'
      label = 'ملف'
      fieldType = 'file'
    } else if (enumField) {
      backgroundColor = '#f0fdf4'
      borderColor = '#dcfce7'
      icon = '📋'
      label = `قائمة (${hasEnum ? field.enum.length : '?'})`
      fieldType = 'select'
    } else {
      // تحديد النوع بناءً على خصائص الحقل
      if (field.type === 'number' || field.format === 'int32' || field.format === 'double') {
        fieldType = 'number'
      } else if (field.format === 'date' || field.format === 'date-time') {
        fieldType = 'date'
      } else if (field.name && field.name.endsWith('Id') && !field.name.endsWith('_Id')) {
        // الحقول التي تنتهي بـ Id ولكن ليس _Id (مثل UserId) - نعاملها كنص عادي
        fieldType = 'text'
      }
    }
    
    return {
      ...field,
      isFileField: fileField,
      isEnumField: enumField,
      isForeignKeyField: foreignKeyField,
      hasEnum: hasEnum,
      enumValues: hasEnum ? field.enum : [],
      foreignKeyTable: foreignKeyField ? getForeignKeyTableName(field.name) : '',
      backgroundColor,
      borderColor,
      icon,
      label,
      fieldType // نوع الحقل المستنتج
    }
  }

  function handleSaveMeta(newMeta: any) {
    if (!details || !editingField) return
    const screenKey = `${details.module}::${details.name}`
    const existing = loadMetadata(screenKey) || {}
    existing[editingField] = newMeta
    saveMetadata(screenKey, existing)
    // reflect change in the localDetails view
    try {
      if (localDetails && localDetails.fields) {
        const arr = Array.isArray(localDetails.fields) ? localDetails.fields : Array.from(Object.entries(localDetails.fields || {}))
        for (let i = 0; i < arr.length; i++) {
          const f = arr[i]
          const fname = Array.isArray(f) ? f[0] : f.name
          if (fname === editingField) {
            if (Array.isArray(f)) { arr[i][1].meta = newMeta } else { arr[i].meta = newMeta }
          }
        }
        setLocalDetails({ ...localDetails, fields: arr })
      }
    } catch (e) {}
    setEditingField(null)
    setEditingMeta(null)
  }

  function handleBulkImport(importAndRun: boolean) {
    if (!details) return
    const fields = getFilteredFields()
    const candidates = fields.filter((f:any) => Array.isArray(f.enum) && f.enum.length > 0)
    if (candidates.length === 0) {
      alert('لا توجد حقول بEnums للاستيراد من Swagger')
      return
    }
    const names = candidates.map((c:any) => c.name).join(', ')
    const ok = window.confirm(`ستقوم باستيراد enums للحقول التالية:\n${names}\n\nالمتابعة؟`)
    if (!ok) return
    const screenKey = `${details.module}::${details.name}`
    const existing = loadMetadata(screenKey) || {}
    for (const f of candidates) {
      const curr = existing[f.name] || {}
      const metaOpts = Array.isArray(curr.options) ? curr.options : []
      if (metaOpts.length === 0) {
        existing[f.name] = { ...curr, options: f.enum, widgetType: 'select' }
      }
    }
    saveMetadata(screenKey, existing)
    try {
      const arr = Array.isArray(localDetails.fields) ? localDetails.fields : Array.from(Object.entries(localDetails.fields || {}))
      for (let i = 0; i < arr.length; i++) {
        const f = arr[i]
        const fname = Array.isArray(f) ? f[0] : f.name
        if (existing[fname]) {
          if (Array.isArray(f)) { arr[i][1].meta = existing[fname] } else { arr[i].meta = existing[fname] }
        }
      }
      setLocalDetails({ ...localDetails, fields: arr })
    } catch (e) {}
    if (importAndRun) {
      try { onCreate(details.module, details.name) } catch (e) {}
    } else {
      alert(`تم استيراد enums ل ${candidates.length} حقلاً من Swagger.`)
    }
  }

  // دالة لتغيير نوع الحقل يدوياً
  function handleChangeFieldType(fieldName: string, newType: string) {
    if (!details) return
    const screenKey = `${details.module}::${details.name}`
    const existing = loadMetadata(screenKey) || {}
    const currentMeta = existing[fieldName] || {}
    
    const updatedMeta = {
      ...currentMeta,
      widgetType: newType
    }
    
    existing[fieldName] = updatedMeta
    saveMetadata(screenKey, existing)
    
    // تحديث الواجهة
    try {
      if (localDetails && localDetails.fields) {
        const arr = Array.isArray(localDetails.fields) ? localDetails.fields : Array.from(Object.entries(localDetails.fields || {}))
        for (let i = 0; i < arr.length; i++) {
          const f = arr[i]
          const fname = Array.isArray(f) ? f[0] : f.name
          if (fname === fieldName) {
            if (Array.isArray(f)) { arr[i][1].meta = updatedMeta } else { arr[i].meta = updatedMeta }
          }
        }
        setLocalDetails({ ...localDetails, fields: arr })
      }
    } catch (e) {}
  }

  // عرض الحقول المجمعة
  function renderGroupedFields() {
    const fields = getFilteredFields()
    
    return (
      <div>
        {/* عرض الحقول غير المجمعة أولاً */}
        {fields.filter(field => !getFieldGroup(field.name)).map((f, idx) => (
          <FieldItem key={idx} field={f} idx={idx} />
        ))}
        
        {/* عرض المجموعات */}
        {Object.entries(fieldGroups).map(([groupName, groupFields]) => {
          const groupFieldObjects = fields.filter(f => groupFields.includes(f.name))
          if (groupFieldObjects.length === 0) return null
          
          return (
            <div key={groupName} style={{
              border: '2px solid #e5e7eb',
              borderRadius: '8px',
              marginBottom: '12px',
              overflow: 'hidden'
            }}>
              <div style={{
                background: '#f8fafc',
                padding: '8px 12px',
                borderBottom: '1px solid #e5e7eb',
                display: 'flex',
                justifyContent: 'space-between',
                alignItems: 'center'
              }}>
                <strong>{groupName}</strong>
                <div style={{ display: 'flex', gap: '8px' }}>
                  <button
                    className="btn btn-secondary"
                    onClick={() => deleteGroup(groupName)}
                    style={{ fontSize: '0.7rem', padding: '2px 6px' }}
                  >
                    حذف المجموعة
                  </button>
                </div>
              </div>
              <div style={{ padding: '8px' }}>
                {groupFieldObjects.map((f, idx) => (
                  <FieldItem key={idx} field={f} idx={idx} />
                ))}
              </div>
            </div>
          )
        })}
      </div>
    )
  }

  // مكون عنصر الحقل
  function FieldItem({ field, idx }: { field: any; idx: number }) {
    const fieldInfo = getFieldInfo(field)
    const currentGroup = getFieldGroup(field.name)
    
    return (
      <li key={idx} style={{
        display:'flex',
        justifyContent:'space-between',
        alignItems:'flex-start', 
        background: fieldInfo.backgroundColor,
        padding: (fieldInfo.isFileField || fieldInfo.isEnumField || fieldInfo.isForeignKeyField) ? '8px' : '4px',
        border: `1px solid ${fieldInfo.borderColor}`,
        borderRadius: '6px',
        marginBottom: '4px'
      }}>
        <div style={{flex: 1}}>
          <div style={{display: 'flex', alignItems: 'center', gap: 8, marginBottom: 4, flexWrap: 'wrap'}}>
            <b style={{color: fieldInfo.isForeignKeyField ? '#7c3aed' : 'inherit'}}>
              {field.name}
            </b>
            {fieldInfo.icon && (
              <span style={{
                color: fieldInfo.isForeignKeyField ? '#7c3aed' : 
                       fieldInfo.isFileField ? '#0369a1' : 
                       '#059669',
                fontSize: '0.9rem',
                fontWeight: fieldInfo.isForeignKeyField ? '600' : 'normal'
              }}>
                {fieldInfo.icon} {fieldInfo.label}
              </span>
            )}
            {currentGroup && (
              <span style={{
                background: '#6366f1',
                color: 'white',
                fontSize: '0.7rem',
                padding: '2px 6px',
                borderRadius: '4px'
              }}>
                {currentGroup}
              </span>
            )}
          </div>
          
          {/* باقي محتوى الحقل كما هو */}
          <div style={{fontSize:'0.85rem',color:'#6b7280', marginBottom: 4}}>
            {field.type}{field.format ? ` (${field.format})` : ''}
            {field.required ? ' • مطلوب' : ''}
            {fieldInfo.isForeignKeyField ? ' • مفتاح خارجي' : ''}
          </div>

          {fieldInfo.isForeignKeyField && fieldInfo.foreignKeyTable && (
            <div style={{
              marginTop: 4,
              fontSize: '0.8rem',
              color: '#7c3aed',
              background: 'rgba(255,255,255,0.7)',
              padding: '2px 6px',
              borderRadius: 4,
              border: '1px solid #e9d5ff',
              display: 'inline-block'
            }}>
              يشير إلى: {fieldInfo.foreignKeyTable}
            </div>
          )}

          {fieldInfo.hasEnum && (
            <div style={{
              marginTop: 4,
              fontSize: '0.8rem',
              color: '#374151',
              background: 'white',
              padding: '4px 8px',
              borderRadius: 4,
              border: '1px solid #e5e7eb'
            }}>
              <strong>خيارات:</strong> {fieldInfo.enumValues.slice(0,6).join(', ')}
              {fieldInfo.enumValues.length > 6 ? ` +${fieldInfo.enumValues.length - 6}...` : ''}
            </div>
          )}

          <div style={{
            marginTop: 6,
            display: 'flex',
            alignItems: 'center',
            gap: 8,
            flexWrap: 'wrap'
          }}>
            <span style={{fontSize: '0.8rem', color: '#6b7280'}}>
              النوع: <strong>{fieldInfo.fieldType}</strong>
            </span>
            
            {!fieldInfo.isForeignKeyField && (
              <select 
                value={fieldInfo.fieldType}
                onChange={(e) => handleChangeFieldType(field.name, e.target.value)}
                style={{
                  fontSize: '0.7rem',
                  padding: '2px 4px',
                  border: '1px solid #d1d5db',
                  borderRadius: '4px',
                  background: 'white'
                }}
              >
                <option value="text">نص</option>
                <option value="number">رقم</option>
                <option value="date">تاريخ</option>
                <option value="select">قائمة</option>
                <option value="file">ملف</option>
              </select>
            )}
            
            {fieldInfo.isForeignKeyField && (
              <span style={{
                fontSize: '0.7rem',
                color: '#7c3aed',
                background: '#f3e8ff',
                padding: '2px 6px',
                borderRadius: '4px'
              }}>
                🔒 نوع ثابت (FK)
              </span>
            )}

            {/* أزرار إدارة المجموعات */}
            {groupingMode && (
              <div style={{ display: 'flex', gap: '4px', flexWrap: 'wrap' }}>
                {Object.keys(fieldGroups).map(groupName => (
                  <button
                    key={groupName}
                    onClick={() => {
                      if (currentGroup === groupName) {
                        removeFieldFromGroup(field.name, groupName)
                      } else {
                        if (currentGroup) {
                          moveFieldToGroup(field.name, currentGroup, groupName)
                        } else {
                          addFieldToGroup(field.name, groupName)
                        }
                      }
                    }}
                    style={{
                      fontSize: '0.7rem',
                      padding: '2px 6px',
                      background: currentGroup === groupName ? '#10b981' : '#6b7280',
                      color: 'white',
                      border: 'none',
                      borderRadius: '4px',
                      cursor: 'pointer'
                    }}
                  >
                    {currentGroup === groupName ? `في ${groupName}` : `نقل إلى ${groupName}`}
                  </button>
                ))}
                <button
                  onClick={() => {
                    const newGroupName = prompt('أدخل اسم المجموعة الجديدة:')
                    if (newGroupName) {
                      createNewGroup(newGroupName)
                      addFieldToGroup(field.name, newGroupName)
                    }
                  }}
                  style={{
                    fontSize: '0.7rem',
                    padding: '2px 6px',
                    background: '#3b82f6',
                    color: 'white',
                    border: 'none',
                    borderRadius: '4px',
                    cursor: 'pointer'
                  }}
                >
                  مجموعة جديدة
                </button>
              </div>
            )}
          </div>
        </div>
        
        <div style={{display:'flex',gap:8, flexDirection: 'column'}}>
          <button 
            className="btn btn-secondary" 
            onClick={() => openEditorForField(field.name)}
            style={{fontSize: '0.8rem', padding: '4px 8px'}}
          >
            تحرير متقدم
          </button>
        </div>
      </li>
    )
  }

  return (
    <div className={`modal ${details ? 'open' : ''}`} id="screen-details-modal">
      <div className="modal-content">
        <div className="modal-header">
          <h3 className="modal-title">تفاصيل الشاشة</h3>
          <button className="btn btn-secondary" onClick={onClose}>إغلاق</button>
        </div>
        <div className="modal-body" id="screen-details-body" style={{maxHeight:'60vh', overflow:'auto'}}>
          {localDetails ? (
            <div>
              <h3 style={{marginTop:0}}>{localDetails.module} / {localDetails.name}</h3>
              
              {/* أزرار إدارة المجموعات */}
              <div style={{marginBottom: '16px', display: 'flex', gap: '8px', flexWrap: 'wrap'}}>
                <button 
                  className={`btn ${groupingMode ? 'btn-primary' : 'btn-secondary'}`}
                  onClick={() => setGroupingMode(!groupingMode)}
                >
                  {groupingMode ? 'إنهاء التجميع' : 'وضع التجميع'}
                </button>
                
                {groupingMode && (
                  <button 
                    className="btn btn-success"
                    onClick={() => {
                      const newGroupName = prompt('أدخل اسم المجموعة الجديدة:')
                      if (newGroupName) {
                        createNewGroup(newGroupName)
                      }
                    }}
                  >
                    مجموعة جديدة
                  </button>
                )}
                
                {Object.keys(fieldGroups).length > 0 && (
                  <button 
                    className="btn btn-amber"
                    onClick={() => {
                      if (confirm('هل تريد تصدير مجموعات الحقول؟')) {
                        const dataStr = JSON.stringify(fieldGroups, null, 2)
                        const dataBlob = new Blob([dataStr], {type: 'application/json'})
                        const url = URL.createObjectURL(dataBlob)
                        const link = document.createElement('a')
                        link.href = url
                        link.download = `fieldGroups_${localDetails.module}_${localDetails.name}.json`
                        link.click()
                      }
                    }}
                  >
                    تصدير المجموعات
                  </button>
                )}
              </div>

              <div style={{marginTop:8}}>
                <b>العمليات:</b>
                <ul>
                  {Array.from(localDetails.operations?.values?.()||[]).map((op:any,idx:number)=> (
                    <li key={idx}>{op.method} {op.operationId} <div style={{fontSize:'0.85rem',color:'#6b7280'}}>{op.summary}</div></li>
                  ))}
                </ul>
              </div>

              <div style={{marginTop:8}}>
                <b>الحقول:</b>
                <div style={{display:'flex',gap:12}}>
                  <div style={{flex:1}}>
                    {/* مفتاح الألوان */}
                    <div style={{display: 'flex', gap: 12, marginBottom: 12, padding: 8, background: '#f8fafc', borderRadius: 6, flexWrap: 'wrap'}}>
                      <div style={{display: 'flex', alignItems: 'center', gap: 4}}>
                        <div style={{width: 12, height: 12, background: '#fef7ff', border: '1px solid #f3e8ff', borderRadius: 2}}></div>
                        <span style={{fontSize: '0.85rem'}}>مفاتيح خارجية (_Id)</span>
                      </div>
                      <div style={{display: 'flex', alignItems: 'center', gap: 4}}>
                        <div style={{width: 12, height: 12, background: '#f0f9ff', border: '1px solid #e0f2fe', borderRadius: 2}}></div>
                        <span style={{fontSize: '0.85rem'}}>حقول ملفات</span>
                      </div>
                      <div style={{display: 'flex', alignItems: 'center', gap: 4}}>
                        <div style={{width: 12, height: 12, background: '#f0fdf4', border: '1px solid #dcfce7', borderRadius: 2}}></div>
                        <span style={{fontSize: '0.85rem'}}>حقول قوائم</span>
                      </div>
                      {groupingMode && (
                        <div style={{display: 'flex', alignItems: 'center', gap: 4}}>
                          <div style={{width: 12, height: 12, background: '#6366f1', borderRadius: 2}}></div>
                          <span style={{fontSize: '0.85rem'}}>حقول مجمعة</span>
                        </div>
                      )}
                    </div>

                    {groupingMode && (
                      <div style={{
                        background: '#fef3c7',
                        padding: '8px',
                        borderRadius: '6px',
                        marginBottom: '12px',
                        border: '1px solid #f59e0b'
                      }}>
                        <strong>وضع التجميع نشط:</strong> يمكنك الآن سحب الحقول إلى المجموعات باستخدام الأزرار الظاهرة
                      </div>
                    )}

                    <ul>
                      {renderGroupedFields()}
                    </ul>

                    {/* إحصائيات الحقول */}
                    <div style={{marginTop: 12, padding: 8, background: '#f8fafc', borderRadius: 6}}>
                      <div style={{fontSize: '0.85rem', color: '#6b7280'}}>
                        <strong>الإحصائيات:</strong> {getFilteredFields().length} حقل • 
                        🔗 مفاتيح: {getFilteredFields().filter(f => isForeignKeyField(f)).length} • 
                        📎 ملفات: {getFilteredFields().filter(f => isFileField(f)).length} • 
                        📋 قوائم: {getFilteredFields().filter(f => isEnumField(f)).length} •
                        📁 مجموعات: {Object.keys(fieldGroups).length}
                      </div>
                      <div style={{fontSize: '0.8rem', color: '#9ca3af', marginTop: 4}}>
                        💡 يمكن تغيير نوع أي حقل (ما عدا المفاتيح الخارجية) من القائمة المنسدلة
                      </div>
                    </div>
                  </div>

                  <div style={{width:360,borderLeft:'1px solid #e5e7eb',paddingLeft:12}}>
                    <h4>معاينة الشاشة (Preview)</h4>
                    <div style={{marginBottom:8}}>أدخل قيم المعاينة لكل الحقول مفصولة بنقطة فاصلة: <i>field=value; other=5</i></div>
                    <input className="form-input" value={Object.entries(previewValues).map(([k,v])=>`${k}=${v}`).join('; ')} onChange={(e)=>{
                      const text = e.target.value
                      const vals:any = {}
                      text.split(';').map(s=>s.trim()).filter(Boolean).forEach(pair=>{
                        const [k,v] = pair.split('='); if (k) { const num = Number(v); vals[k.trim()] = !Number.isNaN(num) ? num : v?.trim() }
                      })
                      setPreviewValues(vals)
                    }} />
                  </div>
                </div>
              </div>

              <div style={{marginTop:12,display:'flex',gap:8, flexWrap: 'wrap'}}>
                <button className="btn btn-primary" onClick={() => onGenerate(details.module, details.name)}>تحميل سكربت</button>
                <button className="btn btn-success" onClick={() => onCreate(details.module, details.name)}>تشغيل الآن</button>
                <button className="btn btn-amber" onClick={() => handleBulkImport(false)}>استيراد Enums من Swagger</button>
                <button className="btn btn-amber" onClick={() => handleBulkImport(true)}>استيراد وتشغيل المولد</button>
                <button className="btn btn-secondary" onClick={onClose}>إغلاق</button>
              </div>
            </div>
          ) : <div>لا توجد تفاصيل</div>}
        </div>
        <div className="modal-footer"><button className="btn btn-secondary" onClick={onClose}>إغلاق</button></div>
      </div>

      <FieldEditorModal
        open={!!editingField}
        fieldName={editingField}
        fieldDef={editingField ? details?.fields?.get(editingField) : {}}
        meta={editingMeta}
        fieldsList={getFilteredFields()}
        onClose={() => { setEditingField(null); setEditingMeta(null) }}
        onSave={handleSaveMeta}
      />
    </div>
  )
}
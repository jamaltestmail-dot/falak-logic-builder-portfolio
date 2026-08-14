import React, { useEffect, useState } from 'react'
import '../styles/field-editor.css'
import { evaluateFormula } from '../utils/fieldEvaluator'

export default function FieldEditorModal({ open, fieldName, fieldDef, meta, onClose, onSave, fieldsList = [] }: any) {
  const [label, setLabel] = useState('')
  const [visible, setVisible] = useState(true)
  const [required, setRequired] = useState(false)
  const [widget, setWidget] = useState('text')
  const [formula, setFormula] = useState('')
  const [dependencies, setDependencies] = useState('')
  const [rules, setRules] = useState<any[]>([])
  const [previewValues, setPreviewValues] = useState<any>({})
  const [formulaResult, setFormulaResult] = useState<any>(null)
  const [optionsText, setOptionsText] = useState('')
  const [defaultValue, setDefaultValue] = useState<any>(null)
  const [importedFromSwagger, setImportedFromSwagger] = useState(false)
  
  // حالة جديدة لتخزين معلومات الحقول المتاحة (مع بيانات الـ enum و FK)
  const [availableFields, setAvailableFields] = useState<any[]>([])

  // دالة للكشف عن حقول الـ Foreign Key (تنتهي بـ _Id فقط)
  const isForeignKeyField = (field: any): boolean => {
    if (!field) return false
    return field.name && field.name.endsWith('_Id')
  }

  // دالة لاستخراج اسم الجدول من اسم حقل الـ FK
  const getForeignKeyTableName = (fieldName: string): string => {
    if (!fieldName) return ''
    let tableName = fieldName.replace(/_Id$/, '')
    tableName = tableName
      .replace(/([A-Z])/g, ' $1')
      .replace(/_/g, ' ')
      .trim()
    tableName = tableName.charAt(0).toUpperCase() + tableName.slice(1)
    return tableName
  }

  // دالة لتحميل معلومات الحقول المتاحة مع بيانات الـ enum و FK
  useEffect(() => {
    if (!open) return
    
    const enrichedFields = fieldsList.map((field: any) => ({
      ...field,
      hasEnum: Array.isArray(field.enum) && field.enum.length > 0,
      enumValues: Array.isArray(field.enum) ? field.enum : [],
      isForeignKey: isForeignKeyField(field),
      foreignKeyTable: isForeignKeyField(field) ? getForeignKeyTableName(field.name) : ''
    }))
    
    setAvailableFields(enrichedFields)
  }, [open, fieldsList])

  // دالة للكشف عن حقول الملفات
  const isFileField = (): boolean => {
    if (fieldDef?.format === 'binary') return true
    if (fieldName && fieldName.includes('.file')) return true
    if (fieldName && fieldName.includes('.path')) return true
    if (fieldDef?.type === 'array' && 
        (fieldDef.items?.$ref?.includes('FileOperationModel') || 
         fieldDef.items?.$ref?.includes('File') || 
         fieldDef.items?.$ref?.includes('Upload'))) {
      return true
    }
    if (fieldName && fieldName.includes('.operation')) return true
    if (fieldName && fieldName.includes('.index')) return true
    return false
  }

  // دالة للكشف عن حقول الـ enum
  const isEnumField = (): boolean => {
    if (Array.isArray(fieldDef?.enum) && fieldDef.enum.length > 0) return true
    if (fieldDef?.format === 'select' || fieldDef?.widgetType === 'select') return true
    if (fieldName && (
        fieldName.includes('Type') ||
        fieldName.includes('Status') ||
        fieldName.includes('Category') ||
        fieldName.includes('List') ||
        fieldName.includes('Options') ||
        fieldName.includes('Choice') ||
        fieldName.includes('Mode') ||
        fieldName.includes('Level') ||
        fieldName.includes('Gender') ||
        fieldName.includes('Country') ||
        fieldName.includes('City') ||
        fieldName.includes('State') ||
        fieldName.includes('Language') ||
        fieldName.includes('Currency')
    )) return true
    return false
  }

  // تحديد نوع الواجهة الافتراضي بناءً على خصائص الحقل
  const determineDefaultWidget = (): string => {
    // إذا كان الحقل Foreign Key، استخدم select
    if (isForeignKeyField({ name: fieldName })) return 'foreignkey'
    
    if (isFileField()) return 'file'
    
    const metaOpts = Array.isArray(meta?.options) ? meta.options : []
    const enumOpts = Array.isArray(fieldDef?.enum) ? fieldDef.enum : []
    const hasOptions = metaOpts.length > 0 || enumOpts.length > 0
    
    if (hasOptions) return 'select'
    if (fieldDef?.type === 'number' || fieldDef?.format === 'int32' || fieldDef?.format === 'double') return 'number'
    if (fieldDef?.format === 'date' || fieldDef?.format === 'date-time') return 'date'
    
    return 'text'
  }

  // التحقق إذا كان الحقل الحالي هو Foreign Key
  const currentFieldIsForeignKey = isForeignKeyField({ name: fieldName })

  useEffect(() => {
    if (!open) return
    
    console.debug('FieldEditorModal.open', { fieldName, fieldDef, meta, isFK: currentFieldIsForeignKey })
    setLabel(meta?.label || fieldName)
    setVisible(meta?.visible !== undefined ? meta.visible : true)
    setRequired(meta?.required !== undefined ? meta.required : !!fieldDef.required)
    
    // استخدام الدالة الجديدة لتحديد نوع الواجهة
    const defaultWidget = determineDefaultWidget()
    setWidget(meta?.widgetType ?? defaultWidget)
    
    setFormula(meta?.formula || '')
    const depsArr = Array.isArray(meta?.dependencies) ? meta.dependencies : []
    setDependencies(depsArr.join(',') || '')
    
    // معالجة القواعد
    if (Array.isArray(meta?.rules) && meta.rules.length > 0) {
      setRules(meta.rules)
    } else if (depsArr.length > 0) {
      const derived = depsArr.map((d: any) => {
        if (typeof d === 'string') {
          const m = d.match(/^([^=<>!]+)\s*(==|!=|>=|<=|>|<)\s*(.+)$/)
          if (m) return { action: 'show', field: m[1].trim(), op: m[2], value: m[3].trim() }
          return { action: 'show', field: d.trim(), op: '!=', value: '' }
        }
        return null
      }).filter(Boolean)
      setRules(derived)
    } else {
      setRules([])
    }
    
    // معالجة الخيارات والقيمة الافتراضية
    const metaOpts = Array.isArray(meta?.options) ? meta.options : []
    const enumOpts = Array.isArray(fieldDef?.enum) ? fieldDef.enum : []
    const resolvedOptions = metaOpts.length > 0 ? metaOpts : enumOpts
    setOptionsText(resolvedOptions.map(o => String(o)).join(','))
    setDefaultValue(meta?.defaultValue ?? (resolvedOptions.length > 0 ? String(resolvedOptions[0]) : null))
    setImportedFromSwagger(metaOpts.length === 0 && enumOpts.length > 0)
    
    setPreviewValues({})
    setFormulaResult(null)
  }, [open, fieldName, fieldDef, meta, currentFieldIsForeignKey])

  // دالة لاستيراد الـ enum من Swagger
  function handleImportFromSwagger() {
    const enumOpts = Array.isArray(fieldDef?.enum) ? fieldDef.enum : []
    if (enumOpts.length === 0) return
    setOptionsText(enumOpts.map(o => String(o)).join(','))
    setWidget('select')
    setImportedFromSwagger(true)
    if (!defaultValue && enumOpts.length > 0) setDefaultValue(String(enumOpts[0]))
  }

  // معاينة الصيغة
  useEffect(() => {
    try {
      const res = evaluateFormula(formula, previewValues)
      setFormulaResult(res)
    } catch (e) { setFormulaResult(null) }
  }, [formula, previewValues])

  // دالة للحصول على خيارات حقل معين (للاستخدام في القواعد)
  const getFieldOptions = (fieldName: string): string[] => {
    const field = availableFields.find(f => f.name === fieldName)
    return field?.enumValues || []
  }

  // معالجة تغيير الحقل في القاعدة
  const handleRuleFieldChange = (index: number, newFieldName: string) => {
    const newRules = [...rules]
    const targetField = availableFields.find(f => f.name === newFieldName)
    
    newRules[index] = { 
      ...newRules[index], 
      field: newFieldName,
      // إعادة تعيين القيمة إذا كان الحقل الجديد له enum
      value: targetField?.hasEnum ? '' : newRules[index].value
    }
    setRules(newRules)
  }

  // معالجة تغيير نوع الواجهة
  const handleWidgetChange = (newWidget: string) => {
    setWidget(newWidget)
    
    // إذا تم تغيير النوع من select إلى آخر، احتفظ بالخيارات لكن أزل الافتراضي
    if (widget === 'select' && newWidget !== 'select') {
      setDefaultValue(null)
    }
    
    // إذا تم تغيير النوع إلى select وكان هناك enum في Swagger، استورده تلقائياً
    if (newWidget === 'select' && Array.isArray(fieldDef?.enum) && fieldDef.enum.length > 0 && !importedFromSwagger) {
      handleImportFromSwagger()
    }
  }

  function handleSave() {
    const parseValue = (s:string) => {
      if (/^\d+$/.test(s)) return Number(s)
      if (/^\d+\.\d+$/.test(s)) return Number(s)
      const low = s.toLowerCase()
      if (low === 'true') return true
      if (low === 'false') return false
      return s
    }
    
    const opts = optionsText.split(',').map((s:string)=>s.trim()).filter(Boolean).map(parseValue)
    const typedDefault = (defaultValue === null || defaultValue === undefined || defaultValue === '') ? null : parseValue(String(defaultValue))
    
    const newMeta = { 
      label, 
      visible, 
      required, 
      widgetType: widget, 
      dependencies: dependencies.split(',').map((s:string)=>s.trim()).filter(Boolean), 
      formula: formula || null, 
      rules, 
      options: opts, 
      defaultValue: typedDefault 
    }
    
    onSave(newMeta)
    onClose()
  }

  if (!open) return null
  
  return (
    <div className={`modal open`}>
      <div className="modal-content" style={{maxWidth:800}}>
        <div className="modal-header">
          <h3 className="modal-title">
            تحرير الحقل — {fieldName}
            {currentFieldIsForeignKey && (
              <span style={{
                marginLeft: '8px',
                fontSize: '0.8rem',
                color: '#7c3aed',
                background: '#f3e8ff',
                padding: '2px 8px',
                borderRadius: '12px',
                fontWeight: 'normal'
              }}>
                🔗 مفتاح خارجي
              </span>
            )}
          </h3>
          <button className="btn btn-secondary" onClick={onClose}>إغلاق</button>
        </div>
        <div className="modal-body">
          {/* معلومات الحقل */}
          {currentFieldIsForeignKey && (
            <div style={{
              marginBottom: '16px',
              padding: '12px',
              background: '#faf5ff',
              border: '1px solid #e9d5ff',
              borderRadius: '6px'
            }}>
              <div style={{ display: 'flex', alignItems: 'center', gap: '8px', marginBottom: '4px' }}>
                <span style={{ color: '#7c3aed', fontWeight: '600' }}>💡 حقل مفتاح خارجي</span>
              </div>
              <div style={{ fontSize: '0.85rem', color: '#6b7280' }}>
                هذا الحقل يشير إلى الجدول: <strong>{getForeignKeyTableName(fieldName)}</strong>
              </div>
            </div>
          )}

          {/* الإعدادات الأساسية */}
          <div style={{display:'grid',gridTemplateColumns:'1fr 1fr',gap:12, marginBottom:16}}>
            <div>
              <label>العلامة (Label)</label>
              <input className="form-input" value={label} onChange={(e)=>setLabel(e.target.value)} />
            </div>
            <div>
              <label>نوع الواجهة</label>
              <select 
                value={widget} 
                onChange={(e) => handleWidgetChange(e.target.value)} 
                className="form-input"
                disabled={currentFieldIsForeignKey} // تعطيل التعديل على حقول FK
              >
                <option value="text">نص</option>
                <option value="number">رقم</option>
                <option value="date">تاريخ</option>
                <option value="select">قائمة</option>
                <option value="file">ملف</option>
                <option value="foreignkey">مفتاح خارجي</option>
              </select>
              {currentFieldIsForeignKey && (
                <div style={{ fontSize: '0.8rem', color: '#6b7280', marginTop: '4px' }}>
                  ⚠️ نوع المفتاح الخارجي ثابت ولا يمكن تغييره
                </div>
              )}
            </div>
            <div>
              <label>مرئي</label>
              <div><input type="checkbox" checked={visible} onChange={(e)=>setVisible(e.target.checked)} /> إظهار الحقل</div>
            </div>
            <div>
              <label>مطلوب</label>
              <div><input type="checkbox" checked={required} onChange={(e)=>setRequired(e.target.checked)} /> حقل مطلوب</div>
            </div>
          </div>

          {/* الصيغ والاعتمادات */}
          <div style={{display:'grid',gridTemplateColumns:'1fr 1fr',gap:12, marginBottom:16}}>
            <div style={{gridColumn:'1 / -1'}}>
              <label>الصيغ المحسوبة (Formula)</label>
              <textarea 
                className="form-input" 
                rows={3} 
                value={formula} 
                onChange={(e)=>setFormula(e.target.value)} 
                placeholder="مثال: quantity * unitPrice - discount" 
                disabled={currentFieldIsForeignKey}
              />
              {currentFieldIsForeignKey && (
                <div style={{ fontSize: '0.8rem', color: '#6b7280', marginTop: '4px' }}>
                  ⚠️ لا يمكن إضافة صيغ لحقول المفاتيح الخارجية
                </div>
              )}
            </div>
            <div style={{gridColumn:'1 / -1'}}>
              <label>الاعتمادات (Dependencies) - مفصولة بفواصل</label>
              <input 
                className="form-input" 
                value={dependencies} 
                onChange={(e)=>setDependencies(e.target.value)} 
                placeholder="field1, field2==value, field3" 
              />
            </div>
          </div>

          {/* إعدادات القائمة (لـ select و foreignkey) */}
          {(widget === 'select' || widget === 'foreignkey') && (
            <div style={{marginBottom:16, padding:12, background:'#f8fafc', borderRadius:6}}>
              <label style={{fontWeight:'bold', marginBottom:8, display:'block'}}>
                {widget === 'foreignkey' ? 'إعدادات المفتاح الخارجي' : 'إعدادات القائمة'}
              </label>
              <div style={{display:'flex',gap:8,alignItems:'center', marginBottom:8}}>
                <input 
                  className="form-input" 
                  style={{flex:1}} 
                  value={optionsText} 
                  onChange={(e)=>{ setOptionsText(e.target.value); if (importedFromSwagger) setImportedFromSwagger(false) }} 
                  placeholder="خيار1,خيار2,خيار3" 
                  disabled={widget === 'foreignkey'}
                />
                {Array.isArray(fieldDef?.enum) && fieldDef.enum.length > 0 && !importedFromSwagger && (
                  <button className="btn btn-secondary" onClick={handleImportFromSwagger}>
                    استيراد من Swagger
                  </button>
                )}
                {importedFromSwagger && (
                  <div style={{fontSize:12,color:'#064e3b',padding:'6px 8px',background:'#ecfdf5',borderRadius:6}}>
                    تم الاستيراد من Swagger
                  </div>
                )}
              </div>
              <div>
                <label>القيمة الافتراضية</label>
                <select 
                  className="form-input" 
                  value={defaultValue ?? ''} 
                  onChange={(e)=>setDefaultValue(e.target.value)}
                >
                  <option value="">-- لا شيء --</option>
                  {optionsText.split(',').map(s=>s.trim()).filter(Boolean).map((opt:string, i:number)=> 
                    <option key={i} value={opt}>{opt}</option>
                  )}
                </select>
              </div>
              {widget === 'foreignkey' && (
                <div style={{ fontSize: '0.8rem', color: '#6b7280', marginTop: '8px' }}>
                  💡 سيتم تحميل خيارات المفتاح الخارجي تلقائياً من الجدول المستهدف
                </div>
              )}
            </div>
          )}

          {/* معاينة الصيغة */}
          {!currentFieldIsForeignKey && (
            <div style={{marginBottom:16}}>
              <h4>معاينة الصيغة</h4>
              <div style={{display:'flex',gap:8,alignItems:'center'}}>
                <input 
                  className="form-input" 
                  placeholder="مثال: quantity=10; unitPrice=5" 
                  value={Object.entries(previewValues).map(([k,v])=>`${k}=${v}`).join('; ')} 
                  onChange={(e)=>{
                    const text = e.target.value
                    const vals:any = {}
                    text.split(';').map(s=>s.trim()).filter(Boolean).forEach(pair=>{
                      const [k,v] = pair.split('='); 
                      if (k) { 
                        const num = Number(v); 
                        vals[k.trim()] = !Number.isNaN(num) ? num : v?.trim() 
                      }
                    })
                    setPreviewValues(vals)
                  }} 
                />
                <div style={{padding:'6px 10px',background:'#f3f4f6',borderRadius:6}}>
                  Result: <b>{String(formulaResult)}</b>
                </div>
              </div>
            </div>
          )}

          {/* بناء القواعد - النسخة المحسنة */}
          <div style={{marginBottom:16}}>
            <h4>بناء القواعد (Rules)</h4>
            <div style={{maxHeight:300, overflow:'auto', padding:8, background:'#f8fafc', borderRadius:6}}>
              {rules.map((r, idx) => {
                const targetField = availableFields.find(f => f.name === r.field)
                const fieldOptions = targetField?.enumValues || []
                const hasEnumOptions = fieldOptions.length > 0
                const isTargetFK = targetField?.isForeignKey
                
                return (
                  <div key={idx} style={{
                    display:'flex',
                    gap:8,
                    alignItems:'center',
                    marginBottom:8, 
                    padding:8, 
                    background:'white', 
                    borderRadius:4,
                    border: isTargetFK ? '1px solid #e9d5ff' : '1px solid #e5e7eb'
                  }}>
                    {/* Action */}
                    <select 
                      value={r.action||'show'} 
                      onChange={(e)=>{ const copy = [...rules]; copy[idx].action = e.target.value; setRules(copy) }}
                      style={{width:100}}
                    >
                      <option value="show">إظهار</option>
                      <option value="hide">إخفاء</option>
                      <option value="enable">تفعيل</option>
                      <option value="disable">تعطيل</option>
                    </select>
                    
                    {/* Field Selection */}
                    <select 
                      className="form-input" 
                      style={{width:180}} 
                      value={r.field||''} 
                      onChange={(e) => handleRuleFieldChange(idx, e.target.value)}
                    >
                      <option value="">-- اختر الحقل --</option>
                      {availableFields.map((field:any) => (
                        <option key={field.name} value={field.name}>
                          {field.name} 
                          {field.isForeignKey ? ' 🔗' : ''}
                          {field.hasEnum ? ` (${field.enumValues.length} خيار)` : ''}
                        </option>
                      ))}
                    </select>
                    
                    {/* Operator */}
                    <select 
                      value={r.op||'=='} 
                      onChange={(e)=>{ const copy=[...rules]; copy[idx].op = e.target.value; setRules(copy) }}
                      style={{width:80}}
                    >
                      <option value="==">==</option>
                      <option value="!=">!=</option>
                      <option value=">">&gt;</option>
                      <option value=">=">&gt;=</option>
                      <option value="<">&lt;</option>
                      <option value="<=">&lt;=</option>
                    </select>
                    
                    {/* Value - يظهر select إذا كان للحقل enum */}
                    {hasEnumOptions ? (
                      <select
                        className="form-input"
                        style={{width:140}}
                        value={r.value||''}
                        onChange={(e)=>{ const copy=[...rules]; copy[idx].value = e.target.value; setRules(copy) }}
                      >
                        <option value="">-- اختر قيمة --</option>
                        {fieldOptions.map((opt: string, optIdx: number) => (
                          <option key={optIdx} value={opt}>{opt}</option>
                        ))}
                      </select>
                    ) : (
                      <input 
                        className="form-input" 
                        style={{width:140}} 
                        placeholder={isTargetFK ? "معرف السجل" : "القيمة"} 
                        value={r.value||''} 
                        onChange={(e)=>{ const copy=[...rules]; copy[idx].value = e.target.value; setRules(copy) }} 
                      />
                    )}
                    
                    {/* Delete Button */}
                    <button 
                      className="btn btn-secondary" 
                      onClick={() => { const copy = rules.filter((_,i)=>i!==idx); setRules(copy) }}
                      style={{padding: '4px 8px'}}
                    >
                      حذف
                    </button>
                  </div>
                )
              })}
              
              {rules.length === 0 && (
                <div style={{textAlign:'center', color:'#6b7280', padding:20}}>
                  لا توجد قواعد مضافة
                </div>
              )}
            </div>
            
            <div style={{marginTop:8}}>
              <button 
                className="btn btn-primary" 
                onClick={() => setRules([...rules, { action: 'show', field: '', op: '==', value: '' }])}
              >
                + إضافة قاعدة
              </button>
            </div>
          </div>

          {/* معلومات إضافية */}
          {fieldDef?.enum && (!meta || !meta.options || meta.options.length === 0) && (
            <div style={{marginTop:8,fontSize:12,color:'#6b7280', padding:8, background:'#f3f4f6', borderRadius:4}}>
              💡 خيارات هذا الحقل تم اكتشافها من Swagger: {String((fieldDef.enum||[]).slice(0,5).join(', '))}{(fieldDef.enum||[]).length>5? '...':''}
            </div>
          )}
        </div>
        
        <div className="modal-footer" style={{display:'flex',gap:8}}>
          <button className="btn btn-primary" onClick={handleSave}>حفظ</button>
          <button className="btn btn-secondary" onClick={onClose}>إلغاء</button>
        </div>
      </div>
    </div>
  )
}
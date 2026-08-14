import { Parser } from 'expr-eval'

// Evaluate a formula (expression) with given values object.
// Example formula: "(quantity * unitPrice) - discount"
export function evaluateFormula(formula: string, values: Record<string, any>) {
  if (!formula || !formula.trim()) return null
  try {
    const parser = new Parser()
    const expr = parser.parse(formula)
    // expr-eval expects variable names as identifiers; pass values directly
    return expr.evaluate(values || {})
  } catch (e) {
    return null
  }
}

// Simple rudimentary rule evaluator for dependency rules written as
// strings like "field == value" or "field != value". Returns boolean.
export function evaluateSimpleRule(rule: string, values: Record<string, any>) {
  try {
    if (!rule || !rule.trim()) return true
    // support operators: ==, !=, >, <, >=, <=
    const m = rule.match(/^\s*([a-zA-Z0-9_]+)\s*(==|!=|>=|<=|>|<)\s*(.+)\s*$/)
    if (!m) return true
    const [, field, op, rawVal] = m
    const left = values[field]
    // try to parse rawVal as number or boolean or strip quotes
    let right: any = rawVal
    if (/^['"].*['"]$/.test(rawVal)) right = rawVal.replace(/^['"]|['"]$/g, '')
    else if (/^\d+(?:\.\d+)?$/.test(rawVal)) right = Number(rawVal)
    else if (/^(true|false)$/i.test(rawVal)) right = rawVal.toLowerCase() === 'true'

    switch (op) {
      case '==': return left == right
      case '!=': return left != right
      case '>': return left > right
      case '<': return left < right
      case '>=': return left >= right
      case '<=': return left <= right
    }
  } catch (e) {}
  return true
}

// Rule object format used in metadata:
// { field: string, op: '=='|'!='|'>'|'<'|'>='|'<=', value: string|number|boolean, action: 'show'|'hide'|'enable'|'disable' }
export function evaluateRuleObj(ruleObj: any, values: Record<string, any>) {
  if (!ruleObj || !ruleObj.field) return false
  try {
    const left = values[ruleObj.field]
    let right: any = ruleObj.value
    if (typeof right === 'string') {
      if (/^\d+(?:\.\d+)?$/.test(right)) right = Number(right)
      else if (/^(true|false)$/i.test(right)) right = right.toLowerCase() === 'true'
    }
    const op = ruleObj.op || '=='
    switch (op) {
      case '==': return left == right
      case '!=': return left != right
      case '>': return left > right
      case '<': return left < right
      case '>=': return left >= right
      case '<=': return left <= right
    }
  } catch (e) {}
  return false
}

// Evaluate visibility for a field given its metadata and current values.
export function evaluateFieldVisibility(fieldMeta: any, values: Record<string, any>) {
  // base visibility (default true)
  let visible = fieldMeta?.visible !== undefined ? !!fieldMeta.visible : true
  const rules = fieldMeta?.rules || []
  // apply rules in order; rules are objects with action show/hide
  for (const r of rules) {
    try {
      const cond = evaluateRuleObj(r, values)
      if (cond) {
        if (r.action === 'hide') visible = false
        if (r.action === 'show') visible = true
      }
    } catch (e) {}
  }
  return visible
}

// Evaluate enabled state for a field (default true)
export function evaluateFieldEnabled(fieldMeta: any, values: Record<string, any>) {
  let enabled = fieldMeta?.enabled !== undefined ? !!fieldMeta.enabled : true
  const rules = fieldMeta?.rules || []
  for (const r of rules) {
    try {
      const cond = evaluateRuleObj(r, values)
      if (cond) {
        if (r.action === 'disable') enabled = false
        if (r.action === 'enable') enabled = true
      }
    } catch (e) {}
  }
  return enabled
}

// Compute a field value: if formula defined, evaluate it; else return provided or default
export function evaluateFieldValue(fieldMeta: any, values: Record<string, any>) {
  if (fieldMeta?.formula) {
    try { return evaluateFormula(fieldMeta.formula, values) } catch (e) { return null }
  }
  const name = fieldMeta?.name
  const val = values?.[name]
  if (val !== undefined && val !== null) return val
  // fallback to metadata defaultValue when available
  if (fieldMeta?.defaultValue !== undefined && fieldMeta?.defaultValue !== null) return fieldMeta.defaultValue
  return null
}

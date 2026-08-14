const fs = require('fs')
const path = require('path')
const { execSync } = require('child_process')

const repoRoot = path.resolve(__dirname, '..')
const metaDir = path.join(repoRoot, '.screen_metadata')
if (!fs.existsSync(metaDir)) fs.mkdirSync(metaDir)

const screenKey = 'HR_SYSTEM::CHILD_EDUCATION_POLICY'
const metaPath = path.join(metaDir, `${screenKey}.json`)

// prepare metadata: BRANCH_NO has explicit options, POLICY_TYPE left empty to test swagger fallback
const metadata = {
  "BRANCH_NO": { options: ["الرئيسي","فرع الرياض","فرع جدة"], widgetType: 'select' },
}

fs.writeFileSync(metaPath, JSON.stringify(metadata, null, 2), 'utf8')
console.log('Wrote metadata to', metaPath)

try {
  console.log('Running generator...')
  execSync('./create_screen.sh hr HR_SYSTEM CHILD_EDUCATION_POLICY both ./swagger.json --clean', { cwd: repoRoot, stdio: 'inherit' })
} catch (e) {
  console.error('Generator failed:', e.message)
  process.exit(2)
}

// helper to find generated form file
function findFormFile(dir) {
  const entries = fs.readdirSync(dir, { withFileTypes: true })
  for (const e of entries) {
    const full = path.join(dir, e.name)
    if (e.isDirectory()) {
      const found = findFormFile(full)
      if (found) return found
    } else if (e.isFile()) {
      if (e.name === 'form.tsx') return full
    }
  }
  return null
}

const typesFile = path.join(repoRoot, 'app', 'types', 'child_education_policy.ts')
if (!fs.existsSync(typesFile)) {
  console.error('Types file not found:', typesFile)
  process.exit(3)
}
const typesContent = fs.readFileSync(typesFile, 'utf8')

const hasPolicyUnion = /POLICY_TYPE\s*\?:[\s\S]*\"EMPLOYEE\"/.test(typesContent) || /\"EMPLOYEE\"/.test(typesContent)
if (!hasPolicyUnion) {
  console.error('POLICY_TYPE union not found in types file')
  process.exit(4)
}
console.log('Found POLICY_TYPE union in types file')

// find generated form.tsx under app/routes
const routesDir = path.join(repoRoot, 'app', 'routes')
const formFile = findFormFile(routesDir)
if (!formFile) {
  console.error('form.tsx not found under app/routes')
  process.exit(5)
}
console.log('Found form file:', formFile)
const formContent = fs.readFileSync(formFile, 'utf8')

// check GENERATED_FIELD_METADATA for BRANCH_NO widgetType select and POLICY_TYPE options
const branchMetaMatch = /"BRANCH_NO"\s*:\s*\{([\s\S]*?)\}/.exec(formContent)
const policyMetaMatch = /"POLICY_TYPE"\s*:\s*\{([\s\S]*?)\}/.exec(formContent)

if (!branchMetaMatch) { console.error('BRANCH_NO metadata not found in form.tsx'); process.exit(6) }
if (!policyMetaMatch) { console.error('POLICY_TYPE metadata not found in form.tsx'); process.exit(7) }

const branchBlock = branchMetaMatch[1]
const policyBlock = policyMetaMatch[1]

if (!/"widgetType"\s*:\s*"select"/.test(branchBlock)) { console.error('BRANCH_NO not marked as select in metadata'); process.exit(8) }
console.log('BRANCH_NO properly marked as select in generated metadata')

if (!/\"EMPLOYEE\"/.test(policyBlock) && !/\"JOB_TITLE\"/.test(policyBlock)) { console.error('POLICY_TYPE options not present in generated metadata'); process.exit(9) }
console.log('POLICY_TYPE options appear in generated metadata')

console.log('\nRoundtrip test passed ✅')
process.exit(0)

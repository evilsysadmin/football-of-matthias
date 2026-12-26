import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'

const read = name => readFileSync(new URL('../.github/workflows/' + name, import.meta.url), 'utf8')
const source = read('chess-football-godot-poc.yml')
const endurance = read('football-xi-endurance.yml')
const adapter = read('staging-notify.yml')
const names = [source, endurance].map(yml => yml.match(/^name: (.+)$/m)?.[1])
assert.ok(names.every(Boolean), 'both required CI workflows must have stable names')
assert.equal(adapter.split('\non:\n')[1]?.split('\npermissions:')[0], [
  '  workflow_run:',
  "    workflows: [" + names.map(name => "'" + name + "'").join(', ') + "]",
  '    types: [completed]',
  '    branches: [main]',
].join('\n'), 'either required CI can complete last; no scheduled delivery')
assert.match(adapter, /^permissions:\n  contents: read\n  actions: read$/m)
assert.match(adapter.split('\njobs:\n')[1], /^  signal:\n    uses: evilsysadmin\/shadowops-infra\/\.github\/workflows\/game-staging-signal\.yml@[a-f0-9]{40}\n    secrets:\n      infra_actions_token: \$\{\{ secrets\.SHADOWOPS_INFRA_ACTIONS_TOKEN \}\}\s*$/)
assert.doesNotMatch(adapter, /secrets: inherit|actions\/checkout|download-artifact/)
assert.doesNotMatch(source, /notify_staging:|SHADOWOPS_INFRA_ACTIONS_TOKEN|FOOTBALL_STAGING_WAKEUP_REQUESTED/, 'only shared adapter can notify staging')
assert.match(source, /required_gate:\n    name: Football · required visual gate\n    if: always\(\)\n    needs: \[manager, validate, web_runtime\]/)
assert.ok(source.includes('test "$MANAGER" = success && test "$GODOT" = success && test "$WEB" = success'))
const manager = source.split('\n  manager:\n')[1].split('\n  validate:\n')[0]
const web = source.split('\n  web_runtime:\n')[1].split('\n  required_gate:\n')[0]
assert.ok(manager.includes('run: node e2e/standalone.mjs'), 'source manager browser coverage remains')
assert.ok(web.includes('node e2e/standalone.mjs'), 'actual staging build browser coverage remains')
assert.match(manager, /name: Upload scouting UI screenshots\n        if: failure\(\) \|\| cancelled\(\)\n[\s\S]*?name: football-manager-scouting-ui/)
assert.match(web, /if: always\(\)\n        with:\n          name: football-standalone-ui\n          path: \.artifacts\/standalone\//)
console.log('football shared main CI staging notification and visual retention contracts: OK')

// Verification jobs need checkout contents, not a persisted GitHub token.
assert.equal((source.match(/persist-credentials: false/g) || []).length, 3)
assert.equal((endurance.match(/persist-credentials: false/g) || []).length, 1)
assert.match(manager, /timeout-minutes: 10\n/)
assert.match(source.split('\n  required_gate:\n')[1], /timeout-minutes: 2\n/)

 // Both web jobs must consume the same committed workspace graph.
const readRepo = name => readFileSync(new URL('../' + name, import.meta.url), 'utf8')
const lock = JSON.parse(readRepo('package-lock.json'))
const root = JSON.parse(readRepo('package.json'))
const frontend = JSON.parse(readRepo('frontend/package.json'))
assert.equal(lock.lockfileVersion, 3)
assert.equal(lock.name, root.name)
assert.deepEqual(lock.packages[''].workspaces, root.workspaces)
assert.equal(lock.packages.frontend.name, frontend.name)
assert.equal(lock.packages.frontend.version, frontend.version)
assert.deepEqual(lock.packages.frontend.dependencies, frontend.dependencies)
assert.deepEqual(lock.packages.frontend.devDependencies, frontend.devDependencies)
for (const [name, entry] of Object.entries(lock.packages)) {
  if (!name || name === 'frontend') continue
  if (entry.link) {
    assert.equal(name, 'node_modules/' + frontend.name)
    assert.equal(entry.resolved, 'frontend')
    continue
  }
  const url = new URL(entry.resolved)
  assert.equal(url.origin, 'https://registry.npmjs.org')
  assert.ok(!url.username && !url.password && !url.search && !url.hash)
  assert.match(entry.integrity, /^sha512-[A-Za-z0-9+/]+={0,2}$/)
}
const installer = readRepo('.github/actions/install-web-dependencies/action.yml')
assert.ok(installer.includes('run: npx --yes "npm@$NPM_VERSION" ci --no-audit --no-fund'))
assert.ok(installer.includes("hashFiles('package-lock.json')"))
assert.ok(installer.includes("version=11.6.1"))
assert.doesNotMatch(installer, /npm@\$NPM_VERSION" install/)
assert.doesNotMatch(source, /FOOTBALL_LOCK_PART=/)
assert.ok(manager.includes('uses: ./.github/actions/install-web-dependencies'))
assert.ok(web.includes('uses: ./.github/actions/install-web-dependencies'))

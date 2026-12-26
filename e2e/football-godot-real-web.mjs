#!/usr/bin/env node
// Exercise exported Godot WASM in Chromium, not a mocked iframe.
import { createServer } from 'node:http';
import { createReadStream, existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { resolve, extname, sep } from 'node:path';
import { chromium } from 'playwright';

const root = resolve(process.argv[2] || 'games/chess-football-godot/build/web');
const output = resolve('.artifacts/football-web');
mkdirSync(output, { recursive: true });
if (!existsSync(resolve(root, 'index.html'))) throw new Error('Missing exported Godot index.html');
const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png', '.svg': 'image/svg+xml', '.json': 'application/json' };

// CI runs the actual WebAssembly game from an ephemeral 127.0.0.1 origin.
// The independent R2 bucket must allow the real staging HTTPS origin, not
// localhost with a random port. Verify BOTH real R2 responses, their staging
// CORS headers and SHA-256 on the Node side, then serve those identical bytes
// to the local-only browser through a narrowly scoped Playwright route.
// The normal CI R2 gate separately makes the same live-origin checks.
// Do not weaken Cloudflare's CORS policy or intercept other CDN requests.
// Only these immutable throw-in assets are bridged in local CI.
// Fetch with the real staging Origin and check CORS before supplying the
// identical pinned bytes to Chromium; no public CORS change or global bypass.
async function bridgeVerifiedStagingThrowInR2(page) {
  if (process.env.CI !== 'true') throw new Error('Throw-in R2 bridge is CI-only');
  const base = 'https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v1/';
  const origin = 'https://staging.football.shadowops.dpdns.org';
  const entries = [
    ['fc_matthias_throw_in_front_v1.webp', 'b067265916371607f5228ceffccbbe302b87cd233e3fc3b32da52f796883d932'],
    ['real_enroque_throw_in_front_v1.webp', '5b3cddaef4667b35ba50b0a15455fd1740956b757c61cdb82ce3f3dd2126b61b']
  ];
  for (const [filename, digest] of entries) {
    const url = base + filename;
    const response = await fetch(url, {
      headers: { Origin: origin, 'User-Agent': 'Football-CI-real-Web/1.0' },
      redirect: 'error',
      signal: AbortSignal.timeout(15000)
    });
    const cors = response.headers.get('access-control-allow-origin');
    if (response.status !== 200 || !response.headers.get('content-type')?.toLowerCase().startsWith('image/webp') ||
        (cors !== '*' && cors !== origin)) {
      throw new Error('Throw-in atlas failed staging HTTP/WebP/CORS: ' + filename);
    }
    const raw = Buffer.from(await response.arrayBuffer());
    if (raw.length < 12 || raw.length > 4194304 ||
        raw.toString('ascii', 0, 4) !== 'RIFF' || raw.toString('ascii', 8, 12) !== 'WEBP' ||
        createHash('sha256').update(raw).digest('hex') !== digest) {
      throw new Error('Throw-in atlas integrity mismatch: ' + filename);
    }
    await page.route(url, route => route.fulfill({
      status: 200, contentType: 'image/webp',
      headers: { 'Access-Control-Allow-Origin': '*', 'Cache-Control': 'no-store' },
      body: raw
    }));
    console.log('FOOTBALL_WEB_CI_THROW_IN_R2_VERIFIED', filename, raw.length, digest);
  }
}

async function bridgeVerifiedStagingKeeperR2(page) {
  if (process.env.CI !== 'true') {
    throw new Error('The R2 localhost bridge is only permitted in GitHub CI');
  }
  const meta = JSON.parse(readFileSync('games/chess-football-godot/optional_keeper_catch_v1.json', 'utf8'));
  if (!meta.enabled) return;
  const expectedBase = 'https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v1';
  if (meta.bucket !== 'football' || meta.prefix !== 'atlases/v1/' || meta.cdn_base !== expectedBase) {
    throw new Error('Refusing unexpected keeper bucket, path or public origin');
  }
  const expected = new Map([
    ['fc_matthias', 'fc_matthias_keeper_catch_v1.webp'],
    ['real_enroque', 'real_enroque_keeper_catch_v1.webp']
  ]);
  if (!Array.isArray(meta.entries) || meta.entries.length !== expected.size) {
    throw new Error('Expected exactly two pinned keeper sheets');
  }
  const stagingOrigin = 'https://staging.football.shadowops.dpdns.org';
  for (const entry of meta.entries) {
    const filename = expected.get(entry.team);
    if (!filename || entry.file !== filename || !/^[a-f0-9]{64}$/.test(entry.sha256)) {
      throw new Error('Invalid keeper sheet entry in bundled manifest');
    }
    expected.delete(entry.team);
    const assetUrl = expectedBase + '/' + filename;
    const result = await fetch(assetUrl, {
      headers: { Origin: stagingOrigin, 'User-Agent': 'Football-CI-real-Web/1.0' },
      signal: AbortSignal.timeout(15000)
    });
    if (result.status !== 200 || !result.headers.get('content-type')?.toLowerCase().startsWith('image/webp')) {
      throw new Error('Public keeper WebP unavailable: ' + assetUrl + ' HTTP ' + result.status);
    }
    const cors = result.headers.get('access-control-allow-origin');
    if (cors !== '*' && cors !== stagingOrigin) {
      throw new Error('Staging R2 CORS missing for ' + filename + ': ' + JSON.stringify(cors));
    }
    const raw = Buffer.from(await result.arrayBuffer());
    if (!raw.length || raw.length > 4194304 ||
        raw.toString('ascii', 0, 4) !== 'RIFF' || raw.toString('ascii', 8, 12) !== 'WEBP' ||
        createHash('sha256').update(raw).digest('hex') !== entry.sha256) {
      throw new Error('Keeper R2 byte integrity mismatch for ' + filename);
    }
    await page.route(assetUrl, (route) => route.fulfill({
      status: 200,
      contentType: 'image/webp',
      headers: { 'Access-Control-Allow-Origin': '*', 'Cache-Control': 'no-store' },
      body: raw
    }));
    console.log('FOOTBALL_WEB_CI_KEEPER_R2_VERIFIED', entry.team,
      'bytes=' + raw.length, 'sha256=' + entry.sha256, 'staging_cors=' + cors);
  }
  if (expected.size !== 0) throw new Error('Missing a keeper R2 team');
}

// Cloudflare deliberately allows staging, NOT ephemeral 127.0.0.1 ports.
// This CI-only bridge verifies genuine public R2 bytes and staging CORS first,
// then supplies those exact bytes to the exported WASM on localhost.
async function bridgeVerifiedStagingAnimatedIdleR2(page) {
  if (process.env.CI !== 'true') throw new Error('Animated idle R2 bridge is CI-only');
  const meta = JSON.parse(readFileSync('games/chess-football-godot/optional_animated_idle_v1.json', 'utf8'));
  if (meta.enabled !== true) return;
  const base = 'https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v1';
  const expected = new Map([
    ['fc_matthias', ['fc_matthias_idle_v1.webp', 'ff410746fbb6bfe20b39b7fb99d6e7185d6a27f1416922d0742e0325e9ccb5ed']],
    ['real_enroque', ['real_enroque_idle_v1.webp', '71835fc75eb1e3e9f59c3ebb128ba74dd145ec7df7f6f43562f7af12f5fdc87f']],
    ['keeper', ['keeper_idle_v1.webp', '2ef0cc83f5ba2801ae47cabdfa3c337e9ef7dc75104bef9d3d587c87f42283e3']]
  ]);
  if (meta.bucket !== 'football' || meta.prefix !== 'atlases/v1/' || meta.cdn_base !== base ||
      meta.columns !== 8 || meta.rows !== 5 || !Array.isArray(meta.entries) ||
      meta.entries.length !== expected.size) {
    throw new Error('Unexpected animated idle R2 origin, geometry or entries');
  }
  const stagingOrigin = 'https://staging.football.shadowops.dpdns.org';
  for (const entry of meta.entries) {
    const sheet = expected.get(entry.kind);
    if (!sheet || sheet[0] !== entry.file || sheet[1] !== entry.sha256) {
      throw new Error('Unpinned animated idle WebP entry');
    }
    expected.delete(entry.kind);
    const url = base + '/' + entry.file;
    const response = await fetch(url, {
      headers: { Origin: stagingOrigin, 'User-Agent': 'Football-idle-real-Web-CI/1.0' },
      signal: AbortSignal.timeout(15000)
    });
    if (response.status !== 200 || !response.headers.get('content-type')?.toLowerCase().startsWith('image/webp')) {
      throw new Error('Public R2 idle WebP unavailable: ' + url + ' HTTP ' + response.status);
    }
    const cors = response.headers.get('access-control-allow-origin');
    if (cors !== '*' && cors !== stagingOrigin) {
      throw new Error('R2 idle staging CORS missing for ' + entry.kind + ': ' + JSON.stringify(cors));
    }
    const raw = Buffer.from(await response.arrayBuffer());
    if (!raw.length || raw.length > 4194304 ||
        raw.toString('ascii', 0, 4) !== 'RIFF' || raw.toString('ascii', 8, 12) !== 'WEBP' ||
        createHash('sha256').update(raw).digest('hex') !== sheet[1]) {
      throw new Error('R2 idle WebP byte integrity mismatch: ' + entry.kind);
    }
    await page.route(url, (route) => route.fulfill({
      status: 200, contentType: 'image/webp',
      headers: { 'Access-Control-Allow-Origin': '*', 'Cache-Control': 'no-store' },
      body: raw
    }));
    console.log('FOOTBALL_WEB_CI_IDLE_R2_VERIFIED', entry.kind,
      'bytes=' + raw.length, 'sha256=' + sheet[1], 'staging_cors=' + cors);
  }
  if (expected.size) throw new Error('Missing dedicated idle R2 sheets');
}

// CI's loopback origin is NOT staging and correctly has no bucket CORS.
// Verify the real public R2 response first, then fulfill only these two exact
// paths with their same SHA-pinned bytes for local Chromium/WASM smoke.
async function bridgeVerifiedRunV2R2(page) {
  if (process.env.CI !== 'true') throw new Error('R2 v2 localhost bridge is CI-only');
  const config = JSON.parse(readFileSync('games/chess-football-godot/optional_run_v2.json', 'utf8'));
  const base = 'https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v2';
  const expected = new Map([
    ['fc_matthias', ['fc_matthias_run_v2_clean.webp', 'd686ad08291910bdbfb8454135f917e939b727c7498e3a3b8a93f919cbe48a2f']],
    ['real_enroque', ['real_enroque_run_v2_clean.webp', '4f02d84e6a337389d1bdbeac22ef78eacea8dd32076bc8807bd80ed1466172dd']]
  ]);
  if (config.enabled !== true || config.bucket !== 'football' ||
      config.prefix !== 'atlases/v2/' || config.cdn_base !== base ||
      config.columns !== 8 || config.rows !== 5 ||
      config.shadow_candidate?.enabled !== false ||
      !Array.isArray(config.entries) || config.entries.length !== 2) {
    throw new Error('Unexpected R2 v2 public root, geometry or shadow enablement');
  }
  const origin = 'https://staging.football.shadowops.dpdns.org';
  for (const entry of config.entries) {
    const known = expected.get(entry.kind);
    if (!known || entry.file !== known[0] || entry.sha256 !== known[1]) {
      throw new Error('R2 v2 atlas entry is not pinned');
    }
    expected.delete(entry.kind);
    const url = base + '/' + entry.file;
    const response = await fetch(url, {
      headers: { Origin: origin, 'User-Agent': 'Football-run-v2-Web-CI/1.0' },
      signal: AbortSignal.timeout(15000)
    });
    const cors = response.headers.get('access-control-allow-origin');
    if (response.status !== 200 ||
        !response.headers.get('content-type')?.toLowerCase().startsWith('image/webp') ||
        (cors !== '*' && cors !== origin)) {
      throw new Error('R2 v2 requires HTTP 200, WebP and staging CORS: ' + url);
    }
    const bytes = Buffer.from(await response.arrayBuffer());
    if (bytes.length < 25 || bytes.length > 4194304 ||
        bytes.toString('ascii', 0, 4) !== 'RIFF' ||
        bytes.toString('ascii', 8, 12) !== 'WEBP' ||
        createHash('sha256').update(bytes).digest('hex') !== known[1]) {
      throw new Error('SHA mismatch for v2 R2 WebP: ' + url);
    }
    await page.route(url, route => route.fulfill({
      status: 200, contentType: 'image/webp',
      headers: { 'Access-Control-Allow-Origin': '*', 'Cache-Control': 'no-store' },
      body: bytes
    }));
    console.log('FOOTBALL_WEB_RUN_V2_R2_VERIFIED', entry.kind, bytes.length);
  }
  if (expected.size) throw new Error('Missing R2 v2 club sheet');
}

// CI-only localhost bridge for the two user-uploaded v3 run atlases.
// The staging origin remains the ONLY allowed public R2 browser origin;
// independently verify HTTP, CORS, exact SHA and lossless 12x5 layout first.
async function bridgeVerifiedRunV3R2(page) {
  if (process.env.CI !== 'true') throw new Error('R2 v3 localhost bridge is CI-only');
  const config = JSON.parse(readFileSync('games/chess-football-godot/optional_run_v3.json', 'utf8'));
  const base = 'https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v3';
  const expected = new Map([
    ['fc_matthias', ['fc_matthias_run_v3_clean.webp', '8208785adbda34a893c8445299c32a04714932feabcb8aa41ae39b8a1f9177af']],
    ['real_enroque', ['real_enroque_run_v3_clean.webp', 'be73bb8fee9b1fa830ae7f405c533cb4e2fc7538c9fe248c65b0f9e63a655e01']]
  ]);
  if (config.enabled !== true || config.version !== 3 || config.bucket !== 'football' ||
      config.prefix !== 'atlases/v3/' || config.cdn_base !== base ||
      config.quality_contract !== 'football-run-5views-v3' ||
      config.columns !== 12 || config.rows !== 5 || config.fps !== 18 ||
      config.cell?.width !== 128 || config.cell?.height !== 144 ||
      JSON.stringify(config.views) !== JSON.stringify(['front', 'back', 'side', 'front_diagonal', 'back_diagonal']) ||
      !Array.isArray(config.entries) || config.entries.length !== 2) {
    throw new Error('Unexpected R2 v3 root, pose count or contract');
  }
  const origin = 'https://staging.football.shadowops.dpdns.org';
  for (const entry of config.entries) {
    const known = expected.get(entry.kind);
    if (!known || entry.file !== known[0] || entry.sha256 !== known[1]) {
      throw new Error('R2 v3 atlas entry is not pinned');
    }
    expected.delete(entry.kind);
    const url = base + '/' + entry.file;
    const response = await fetch(url, {
      headers: { Origin: origin, 'User-Agent': 'Football-run-v3-Web-CI/1.0' },
      signal: AbortSignal.timeout(15000)
    });
    const cors = response.headers.get('access-control-allow-origin');
    if (response.status !== 200 ||
        !response.headers.get('content-type')?.toLowerCase().startsWith('image/webp') ||
        (cors !== '*' && cors !== origin)) {
      throw new Error('R2 v3 needs HTTP 200, WebP and staging CORS: ' + url);
    }
    const bytes = Buffer.from(await response.arrayBuffer());
    if (bytes.length < 25 || bytes.length > 4194304 ||
        bytes.toString('ascii', 0, 4) !== 'RIFF' ||
        bytes.toString('ascii', 8, 12) !== 'WEBP' ||
        bytes.toString('ascii', 12, 16) !== 'VP8L' ||
        bytes[20] !== 0x2F ||
        (bytes.readUInt32LE(21) & 0x3FFF) + 1 !== 1536 ||
        ((bytes.readUInt32LE(21) >>> 14) & 0x3FFF) + 1 !== 720 ||
        createHash('sha256').update(bytes).digest('hex') !== known[1]) {
      throw new Error('R2 v3 SHA or 12x5 WebP dimensions mismatch: ' + url);
    }
    // Exact verified bytes, served exclusively to local CI; production R2
    // CORS remains restricted to staging. Godot repeats its SHA check.
    await page.route(url, route => route.fulfill({
      status: 200, contentType: 'image/webp',
      headers: { 'Access-Control-Allow-Origin': '*', 'Cache-Control': 'no-store' },
      body: bytes
    }));
    console.log('FOOTBALL_WEB_RUN_V3_R2_VERIFIED', entry.kind, bytes.length);
  }
  if (expected.size) throw new Error('Missing R2 v3 club sheet');
}

// Playwright's ephemeral http://127.0.0.1 origin is intentionally NOT in
// Cloudflare's CORS allowlist. The live staging-origin check runs above in
// Godot CI; here we re-fetch and verify exact public bytes before fulfilling
// ONLY these two immutable URLs for the localhost-only WASM smoke test.
async function bridgeVerifiedStagingPassShootR2(page) {
  if (process.env.CI !== 'true') throw new Error('Football action bridge is CI-only');
  const manifest = JSON.parse(readFileSync('games/chess-football-godot/optional_pass_shoot_v1.json', 'utf8'));
  if (manifest.enabled !== true) return;
  const base = 'https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v1';
  const expected = new Map([
    ['fc_matthias', ['fc_matthias_pass_shoot_v1.webp', 'ad286ff56d0f1461efaa9aad20fc349203ed9a90b3ea3e45f60d41493b9c2b24']],
    ['real_enroque', ['real_enroque_pass_shoot_v1.webp', '5dae02988c73e1353a17d3ef521949049a1b41c89b97fc01a5042cca691afc36']]
  ]);
  if (manifest.bucket !== 'football' || manifest.prefix !== 'atlases/v1/' ||
      manifest.cdn_base !== base || manifest.columns !== 8 || manifest.rows !== 2 ||
      manifest.fps !== 10 || JSON.stringify(manifest.animations) !== JSON.stringify(['pass', 'shoot']) ||
      !Array.isArray(manifest.entries) || manifest.entries.length !== expected.size) {
    throw new Error('Unexpected Football action R2 origin, layout or entries');
  }
  const stagingOrigin = 'https://staging.football.shadowops.dpdns.org';
  for (const entry of manifest.entries) {
    const known = expected.get(entry.team);
    if (!known || entry.file !== known[0] || entry.sha256 !== known[1]) {
      throw new Error('Unexpected Football pass/shoot sheet: ' + entry.file);
    }
    expected.delete(entry.team);
    const url = base + '/' + entry.file;
    const response = await fetch(url, {
      headers: { Origin: stagingOrigin, 'User-Agent': 'Football-actions-Web-CI/1.0' },
      signal: AbortSignal.timeout(15000)
    });
    const cors = response.headers.get('access-control-allow-origin');
    if (response.status !== 200 ||
        !response.headers.get('content-type')?.toLowerCase().startsWith('image/webp') ||
        (cors !== '*' && cors !== stagingOrigin)) {
      throw new Error('Public R2 action requires valid HTTP, WebP and staging CORS: ' + url);
    }
    const data = Buffer.from(await response.arrayBuffer());
    if (data.length < 25 || data.length > 4194304 ||
        data.toString('ascii', 0, 4) !== 'RIFF' ||
        data.toString('ascii', 8, 12) !== 'WEBP' ||
        data.toString('ascii', 12, 16) !== 'VP8L' ||
        createHash('sha256').update(data).digest('hex') !== known[1]) {
      throw new Error('Public Football action SHA/WebP mismatch: ' + url);
    }
    await page.route(url, route => route.fulfill({
      status: 200, contentType: 'image/webp',
      headers: { 'Access-Control-Allow-Origin': '*', 'Cache-Control': 'no-store' },
      body: data
    }));
    console.log('FOOTBALL_WEB_CI_PASS_SHOOT_R2_VERIFIED', entry.team,
      'bytes=' + data.length, 'sha256=' + known[1], 'staging_cors=' + cors);
  }
  if (expected.size) throw new Error('Missing verified Football action club sheet');
}

// CI-only localhost bridge for two real, immutable Football R2 carry sprites.
// Actual browser staging CORS remains restricted: verify that response first.
async function bridgeVerifiedStagingCarryDribbleR2(page) {
  if (process.env.CI !== 'true') throw new Error('Football carry R2 bridge is CI-only');
  const meta = JSON.parse(readFileSync('games/chess-football-godot/optional_carry_dribble_v1.json', 'utf8'));
  if (meta.enabled !== true) return;
  const base = 'https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v1';
  const expected = new Map([
    ['fc_matthias', ['fc_matthias_carry_dribble_v1.webp', 'd77d23b1a19bd454a829e6a2368aeefbeaa0ca42ee5b1a2ec530218437a0ef9d']],
    ['real_enroque', ['real_enroque_carry_dribble_v1.webp', '39606797cb05c582c598cb5b599cc59104e3926a963bbc445dc0444aaa80bbeb']]
  ]);
  if (meta.bucket !== 'football' || meta.prefix !== 'atlases/v1/' ||
      meta.cdn_base !== base || meta.columns !== 8 || meta.rows !== 2 ||
      meta.quality_contract !== 'football-carry-dribble-side-v1' ||
      meta.cell?.width !== 128 || meta.cell?.height !== 144 ||
      JSON.stringify(meta.animations) !== JSON.stringify(['carry', 'dribble']) ||
      meta.fps?.carry !== 12 || meta.fps?.dribble !== 36 ||
      !Array.isArray(meta.entries) || meta.entries.length !== expected.size) {
    throw new Error('Unexpected Football carry R2 root, layout or entries');
  }
  const origin = 'https://staging.football.shadowops.dpdns.org';
  for (const entry of meta.entries) {
    const known = expected.get(entry.team);
    if (!known || entry.file !== known[0] || entry.sha256 !== known[1]) {
      throw new Error('Unexpected Football carry/dribble sheet: ' + entry.file);
    }
    expected.delete(entry.team);
    const url = base + '/' + entry.file;
    const response = await fetch(url, {
      headers: { Origin: origin, 'User-Agent': 'Football-carry-Web-CI/1.0' },
      signal: AbortSignal.timeout(15000)
    });
    const cors = response.headers.get('access-control-allow-origin');
    if (response.status !== 200 ||
        !response.headers.get('content-type')?.toLowerCase().startsWith('image/webp') ||
        (cors !== '*' && cors !== origin)) {
      throw new Error('R2 carry/dribble failed HTTP, content type or staging CORS: ' + url);
    }
    const data = Buffer.from(await response.arrayBuffer());
    if (data.length < 25 || data.length > 4194304 ||
        data.toString('ascii', 0, 4) !== 'RIFF' ||
        data.toString('ascii', 8, 12) !== 'WEBP' ||
        data.toString('ascii', 12, 16) !== 'VP8L' ||
        data[20] !== 0x2f ||
        createHash('sha256').update(data).digest('hex') !== known[1]) {
      throw new Error('R2 carry/dribble bytes invalid: ' + url);
    }
    await page.route(url, route => route.fulfill({
      status: 200, contentType: 'image/webp',
      headers: { 'Access-Control-Allow-Origin': '*', 'Cache-Control': 'no-store' },
      body: data
    }));
    console.log('FOOTBALL_WEB_CI_CARRY_DRIBBLE_R2_VERIFIED', entry.team, data.length);
  }
  if (expected.size) throw new Error('Missing Football carry/dribble club');
}

// The localhost WASM smoke cannot fetch staging-only R2 CORS directly.
// Verify real public objects with the staging Origin, then bridge ONLY their
// immutable, hash-pinned bytes. Godot still verifies SHA/dimensions on receipt.
async function bridgeVerifiedStagingActionPosesR2(page) {
  if (process.env.CI !== 'true') throw new Error('Action poses R2 bridge is CI-only');
  const meta = JSON.parse(readFileSync('games/chess-football-godot/optional_action_poses_v2.json', 'utf8'));
  if (meta.enabled !== true) return;
  const base = 'https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v2';
  const expected = new Map([
    ['fc_matthias:dribble_cut', '0ebe3ed766f9adf90e3c8327315cbf53282bdb3e1d6dbceac1fa0e4e81cd8c93'],
    ['fc_matthias:dribble_burst', 'd516759fb53668d5fc02daf0581b8d61e1bddbb29b9725e9e4fa3edcd9729d9b'],
    ['fc_matthias:tackle', 'a3c50d36bc62104bb88e60e96da2134c99180bd4afe50dc7d92115271d08b18c'],
    ['fc_matthias:slide_tackle', '21b1f297d52752977d20d7d6d4f2952c5158605922157bf1edb6a063fdd76071'],
    ['real_enroque:dribble_cut', '6acec93d0e91c227c9367ba326330083a4d358b965f78b1df339d588353c37aa'],
    ['real_enroque:dribble_burst', '2625c30ae31784008c3f2c665ec22ce79bfa664f663510ce5d463933c67f54b5'],
    ['real_enroque:tackle', '1e64f42753f9a30d4361008abb99e6f71092d74dc85f05104a822ae9fa82fb77'],
    ['real_enroque:slide_tackle', '819e008a135797e4d3fd901457f2433e08f94358bc43b8b3ef0f1ddc756ec564'],
  ]);
  if (meta.quality_contract !== 'football-approved-r2-action-recomposition-v2' ||
      meta.bucket !== 'football' || meta.prefix !== 'atlases/v2/' ||
      meta.cdn_base !== base || meta.columns !== 8 || meta.rows !== 1 ||
      meta.footline !== 134 ||
      meta.cell?.width !== 128 || meta.cell?.height !== 144 ||
      JSON.stringify(meta.animations) !== JSON.stringify(['dribble_cut', 'dribble_burst', 'tackle', 'slide_tackle']) ||
      JSON.stringify(meta.enabled_actions) !== JSON.stringify(['dribble_cut', 'dribble_burst', 'tackle', 'slide_tackle']) ||
      !Array.isArray(meta.entries) || meta.entries.length !== expected.size) {
    throw new Error('Invalid native action pose R2 contract');
  }
  const origin = 'https://staging.football.shadowops.dpdns.org';
  for (const entry of meta.entries) {
    const key = entry.team + ':' + entry.animation;
    const expectedHash = expected.get(key);
    const filename = entry.team + '_' + entry.animation + '_poses_v2.webp';
    if (!expectedHash || entry.file !== filename || entry.sha256 !== expectedHash) {
      throw new Error('Unpinned or duplicate native action R2 sheet: ' + key);
    }
    expected.delete(key);
    const url = base + '/' + filename;
    const response = await fetch(url, {
      headers: { Origin: origin, 'User-Agent': 'Football-native-action-Web-CI/1.0' },
      signal: AbortSignal.timeout(15000)
    });
    const cors = response.headers.get('access-control-allow-origin');
    if (response.status !== 200 ||
        !response.headers.get('content-type')?.toLowerCase().includes('image/webp') ||
        (cors !== '*' && cors !== origin)) {
      throw new Error('Action R2 requires public WebP 200 + staging CORS: ' + url);
    }
    const data = Buffer.from(await response.arrayBuffer());
    if (data.length < 25 || data.length > 4194304 ||
        data.toString('ascii', 0, 4) !== 'RIFF' ||
        data.toString('ascii', 8, 12) !== 'WEBP' ||
        data.toString('ascii', 12, 16) !== 'VP8L' || data[20] !== 0x2f ||
        ((data.readUInt32LE(21) & 0x3fff) + 1) !== 1024 ||
        (((data.readUInt32LE(21) >>> 14) & 0x3fff) + 1) !== 144 ||
        createHash('sha256').update(data).digest('hex') !== expectedHash) {
      throw new Error('Action R2 bytes/geometry/SHA invalid: ' + url);
    }
    await page.route(url, route => {
      console.log('FOOTBALL_WEB_CI_ACTION_POSES_R2_REQUESTED', key);
      return route.fulfill({
        status: 200, contentType: 'image/webp',
        headers: { 'Access-Control-Allow-Origin': '*', 'Cache-Control': 'no-store' },
        body: data
      });
    });
    console.log('FOOTBALL_WEB_CI_ACTION_POSES_R2_VERIFIED', key, data.length);
  }
  if (expected.size) throw new Error('Missing an action R2 sheet');
}

// Independently verify the approved upstream objects, then prohibit browser
// downloads: the exported PCK must install those exact V5 textures offline.
async function assertBundledHeroV5R2(page) {
  if (process.env.CI !== 'true') throw new Error('Hero V5 bridge is CI-only');
  const meta = JSON.parse(readFileSync('games/chess-football-godot/optional_hero_v5.json', 'utf8'));
  if (meta.enabled !== true) return;
  const base = 'https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v5';
  const origin = 'https://staging.football.shadowops.dpdns.org';
  const expected = new Map([
    ['fc_matthias_locomotion_v5.webp', ['332d71b141db33af14ae755c80d00d26fc90eb9e3810e279de2e6a3b05c059e2', 545550, 3]],
    ['fc_matthias_dribbles_v5.webp', ['0d98a751d53354f77fabf40ddb10fefa848ee70408e05e811cf88f0d409a26ad', 390132, 2]],
    ['real_enroque_locomotion_v5.webp', ['b551b67dde35cd1a7df7c6e1c67004ab8650ef22b750b610d8e78efc049f1529', 523484, 3]],
    ['real_enroque_dribbles_v5.webp', ['d8a90faccd102db66afd1f2c19096738974b54a6f8ea3bb32f09136a7f218da3', 400878, 2]]
  ]);
  if (meta.schema !== 5 || meta.version !== 5 ||
      meta.quality_contract !== 'football-generated-hero-v5-8pose' ||
      meta.bucket !== 'football' || meta.prefix !== 'atlases/v5/' ||
      meta.cdn_base !== base || meta.columns !== 16 ||
      meta.cell?.width !== 128 || meta.cell?.height !== 144 ||
      !Array.isArray(meta.entries) || meta.entries.length !== expected.size) {
    throw new Error('Refusing unknown V5 public R2 asset contract');
  }
  for (const entry of meta.entries) {
    const record = expected.get(entry.file);
    if (!record || entry.sha256 !== record[0] || entry.bytes !== record[1] ||
        entry.columns !== 16 || entry.rows !== record[2] ||
        entry.file !== entry.team + '_' + entry.family + '_v5.webp') {
      throw new Error('Untrusted or duplicate V5 asset ' + entry.file);
    }
    expected.delete(entry.file);
    const url = base + '/' + entry.file;
    const response = await fetch(url, {
      headers: { Origin: origin, 'User-Agent': 'Football-Hero-V5-Web-CI/1.0' },
      signal: AbortSignal.timeout(18000)
    });
    const cors = response.headers.get('access-control-allow-origin');
    if (response.status !== 200 || response.url !== url ||
        !response.headers.get('content-type')?.toLowerCase().startsWith('image/webp') ||
        (cors !== '*' && cors !== origin)) {
      throw new Error('V5 public R2 HTTP/CORS failure: ' + url);
    }
    const data = Buffer.from(await response.arrayBuffer());
    if (data.length !== record[1] || data.length > 4194304 ||
        data.toString('ascii', 0, 4) !== 'RIFF' ||
        data.toString('ascii', 8, 12) !== 'WEBP' ||
        data.toString('ascii', 12, 16) !== 'VP8L' || data[20] !== 0x2F ||
        ((data.readUInt32LE(21) & 0x3FFF) + 1) !== 2048 ||
        (((data.readUInt32LE(21) >>> 14) & 0x3FFF) + 1) !== 144 * record[2] ||
        createHash('sha256').update(data).digest('hex') !== record[0]) {
      throw new Error('V5 byte, SHA or frame layout mismatch: ' + url);
    }
    await page.route(url, (route) => {
      failures.push('UNEXPECTED EXTERNAL V5 ATLAS REQUEST: ' + entry.file);
      return route.abort('blockedbyclient');
    });
    console.log('FOOTBALL_WEB_CI_HERO_V5_VERIFIED', entry.file,
      'bytes=' + data.length, 'sha=' + record[0], 'staging_cors=' + cors);
  }
  if (expected.size) throw new Error('Missing V5 hero sheet(s) for one club');
}

async function assertBundledDenseR2(page) {
  if (process.env.CI !== 'true') throw new Error('Dense kicks bridge is CI-only');
  const base = 'https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/dense-v1';
  const origin = 'https://staging.football.shadowops.dpdns.org';
  const expected = new Map([
    ['fc_matthias_pass_16_v1.webp', '85f06fb25ce9f688d948cdec8d16e35a8b8b9ccc2c31dfe9df63e0bdc6195086'],
    ['fc_matthias_shoot_16_v1.webp', '02657c4c59bbeeea7403cd6dc66cf95d75d24a81553a19c61f60842047e5da60'],
    ['real_enroque_pass_16_v1.webp', 'b5a78aaf2b77f254389f87e17ba612677ff89a1d7441791906ade247a1fc4ad0'],
    ['real_enroque_shoot_16_v1.webp', '2a61e6dd266c1c25499c9e26d4ac6581acd9f614901cc24589b24ff1213925a6'],
    ['fc_matthias_run_front_diagonal_24_v1.webp', 'c900c992044056b7e36d42c8e42c8e7aea00d4fa9e01cab2f96a79d12992a01d'],
    ['real_enroque_run_front_diagonal_24_v1.webp', 'e95bed24beeeadf4f2abd53ec090411dd0798d29be045db6bb502cde2689c0dd'],
  ]);
  for (const [name, sha] of expected) {
    const url = base + '/' + name;
    const response = await fetch(url, {headers: {Origin: origin}, signal: AbortSignal.timeout(20000)});
    const cors = response.headers.get('access-control-allow-origin');
    if (response.status !== 200 || !response.headers.get('content-type')?.includes('image/webp') || (cors !== '*' && cors !== origin)) throw new Error('Dense R2 HTTP/CORS: ' + name);
    const data = Buffer.from(await response.arrayBuffer());
    if (data.length < 25 || data.length > 4194304 || createHash('sha256').update(data).digest('hex') !== sha) throw new Error('Dense R2 SHA: ' + name);
    await page.route(url, route => {
      failures.push('UNEXPECTED EXTERNAL DENSE ATLAS REQUEST: ' + name);
      return route.abort('blockedbyclient');
    });
  }
}

const server = createServer((req, res) => {
  try {
    let path = resolve(root, '.' + decodeURIComponent(new URL(req.url, 'http://localhost').pathname));
    if (path !== root && !path.startsWith(root + sep)) throw new Error('Bad path');
    if (path === root) path = resolve(root, 'index.html');
    if (!existsSync(path)) { res.writeHead(404); res.end('Not found'); return; }
    res.writeHead(200, { 'Content-Type': types[extname(path)] || 'application/octet-stream', 'Cache-Control': 'no-store' });
    createReadStream(path).pipe(res);
  } catch (error) { res.writeHead(400); res.end(String(error)); }
});
await new Promise((ok) => server.listen(0, '127.0.0.1', ok));
const port = server.address().port;
const messages = [];
const failures = [];
let browser;
let page;
try {
  browser = await chromium.launch({ headless: true, args: ['--enable-webgl', '--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  page = await browser.newPage({ viewport: { width: 1280, height: 720 }, deviceScaleFactor: 1 });
  if (process.env.FOOTBALL_CI_KEEPER_R2_BRIDGE === '1') {
    await bridgeVerifiedStagingKeeperR2(page);
    await bridgeVerifiedStagingThrowInR2(page);
    await bridgeVerifiedStagingAnimatedIdleR2(page);
    await bridgeVerifiedRunV2R2(page);
    await bridgeVerifiedRunV3R2(page);
    await bridgeVerifiedStagingPassShootR2(page);
    await bridgeVerifiedStagingCarryDribbleR2(page);
    await bridgeVerifiedStagingActionPosesR2(page);
    await assertBundledHeroV5R2(page);
    await assertBundledDenseR2(page);
  }
  await page.addInitScript(() => {
    window.__chessFootballWebReady = false;
    // Only the locally served CI release enables the in-game diagnostic.
    // Unlike Input.action_press smoke tests, these are actual browser events.
    window.__chessFootballInputProbe = true;
    window.__chessFootballInputSamples = [];
    window.__chessFootballActionPoseReceipts = [];
    window.__chessFootballHeroV5Receipts = [];
    window.__chessFootballDenseKicksInstalled = false;
    window.__chessFootballDenseDiagonalInstalled = false;
    window.addEventListener('message', (event) => {
      if (event.data?.source !== 'chess-football-godot') return;
      if (event.data.type === 'ready') window.__chessFootballWebReady = true;
      if (event.data.type === 'ci-action-poses-installed') {
        window.__chessFootballActionPoseReceipts.push(event.data);
      }
      if (event.data.type === 'ci-hero-v5-installed' || event.data.type === 'ci-hero-v5-progress') {
        window.__chessFootballHeroV5Receipts.push(event.data);
      }
      if (event.data.type === 'ci-dense-kicks-installed' && event.data.team_size === 11 && event.data.sheets === 4) {
        window.__chessFootballDenseKicksInstalled = true;
      }
      if (event.data.type === 'ci-dense-diagonal-installed' && event.data.team_size === 11 && event.data.sheets === 2) {
        window.__chessFootballDenseDiagonalInstalled = true;
      }
      if (event.data.type === 'ci-keyboard-sample') {
        window.__chessFootballInputSamples.push(event.data);
        if (window.__chessFootballInputSamples.length > 400) {
          window.__chessFootballInputSamples.shift();
        }
      }
    });
  });
  page.on('console', (line) => {
    const msg = line.type() + ': ' + line.text();
    messages.push(msg);
    if (line.type() === 'error' && /null function|RuntimeError|abort\(/i.test(msg)) failures.push(msg);
  });
  page.on('pageerror', (error) => failures.push('PAGE ERROR: ' + (error.stack || error.message)));
  page.on('request', (request) => {
    // The retired Chess Studio CDN is no longer a valid Football runtime
    // dependency. Fail on the ATTEMPT, even if DNS happens to resolve.
    // Valid dedicated Football R2 sheets retain their SHA/CORS bridges.
    if (request.url().startsWith(
      'https://assets.chess-studio.shadowops.dpdns.org/football/atlases/'
    )) {
      failures.push('OBSOLETE SHARED CDN REQUEST: ' + request.url());
    }
  });
  // Distinguish a successful localhost R2 bridge from a Web/decoder timeout.
  // Log only pinned public V5 and action atlas responses.
  page.on('response', (response) => {
    if (response.url().startsWith('https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v5/')) {
      console.log('FOOTBALL_WEB_CI_HERO_V5_HTTP', response.status(), response.url().split('/').at(-1));
    }
    if (response.url().startsWith('https://pub-cda6a24cd2f94f7eaaf4d112351bf526.r2.dev/atlases/v2/') &&
        response.url().endsWith('_poses_v2.webp')) {
      console.log('FOOTBALL_WEB_CI_ACTION_POSES_R2_HTTP', response.status(), response.url().split('/').at(-1));
    }
  });
  page.on('requestfailed', (request) => {
    const reason = request.failure()?.errorText || '';
    // Chromium may cancel the redundant streaming fetch when Godot has already
    // consumed the PCK. Only genuine transport failures are fatal here; no
    // successful scene bootstrap will occur if the PCK was actually missing.
    if (reason === 'net::ERR_ABORTED') return;
    failures.push('REQUEST FAILED: ' + request.url() + ' ' + reason);
  });
  const url = 'http://127.0.0.1:' + port + '/index.html';
  console.log('Launching actual Godot Web release:', url);
  await page.goto(url, { waitUntil: 'domcontentloaded', timeout: 30000 });
  await page.waitForFunction(() => window.__chessFootballWebReady === true, null, { timeout: 60000 });
  await page.waitForTimeout(2500);
  if (failures.length) throw new Error('Web runtime errors: ' + failures.slice(0, 8).join('\n'));
  if (await page.locator('canvas').count() === 0) throw new Error('Godot reported ready without canvas');

  // Regression: browser-only arrow keys appeared in the exported InputMap
  // but did not control real matches. Focus Godot's canvas and test both
  // directions/layouts against the actual controlled player's world position.
  // The gameplay script reports these values only for local CI and never
  // alters input or player velocity.
  // A real pointer click avoids Playwright actionability's GPU readPixels stall.
  // The first Web boot requires the same safe focus path as the XI reboot below.
  await page.mouse.click(500, 370);
  await page.waitForFunction(() => document.activeElement?.tagName === 'CANVAS', null, { timeout: 10000 });
  await page.waitForFunction(
    () => window.__chessFootballInputSamples.some((sample) =>
      sample.playable && sample.team_size === 5 && sample.team_players === 10 &&
      sample.pitch_width === 2480 && sample.pitch_height === 1680),
    null, { timeout: 30000 }
  );
  async function expectRealMovement(key, axis, sign, requireTravel = false) {
    const startLength = await page.evaluate(() => window.__chessFootballInputSamples.length);
    const directionKey = axis === 'x' ? 'dx' : 'dy';
    const minimumSamples = requireTravel ? 4 : 2;
    await page.keyboard.down(key);
    try {
      // WebGL software rendering can deliver four real input samples BEFORE
      // a player has advanced four world units. Keep the physical key down
      // until the exported engine proves BOTH direction and signed travel
      // by the SAME player; otherwise we release early and falsely fail.
      // A genuine blocked input still times out and fails the hard gate.
      await page.waitForFunction(
        ({ index, directionKey, sign, minimumSamples, axis, requireTravel }) => {
          const matching = window.__chessFootballInputSamples
            .slice(index).filter((sample) => sample.playable &&
              Number(sample[directionKey]) * sign >= 0.8);
          if (matching.length < minimumSamples) return false;
          if (!requireTravel) return true;
          const firstById = new Map();
          for (const sample of matching) {
            const id = String(sample.player_id);
            const position = Number(sample[axis]);
            if (!firstById.has(id)) firstById.set(id, position);
            if ((position - firstById.get(id)) * sign >= 4) return true;
          }
          return false;
        },
        { index: startLength, directionKey, sign, minimumSamples, axis, requireTravel },
        { timeout: 30000 }
      );
    } finally {
      await page.keyboard.up(key);
    }
    const samples = await page.evaluate(
      (index) => window.__chessFootballInputSamples.slice(index).filter((sample) => sample.playable),
      startLength
    );
    const keySamples = samples.filter((sample) => Number(sample[directionKey]) * sign >= 0.8);
    if (keySamples.length < minimumSamples) {
      throw new Error(`Real Godot Web key ${key} not recognized: ${JSON.stringify(samples.slice(-8))}`);
    }

    // AI/pass handoffs may automatically change which teammate is selected.
    // Never compare world positions belonging to different real players.
    const firstById = new Map();
    let distance = 0;
    for (const sample of keySamples) {
      const id = String(sample.player_id);
      if (!firstById.has(id)) firstById.set(id, Number(sample[axis]));
      distance = Math.max(distance, (Number(sample[axis]) - firstById.get(id)) * sign);
    }
    if (requireTravel && distance < 4) {
      throw new Error(`Real Godot Web key ${key} did not move same player: ${distance.toFixed(2)} game units`);
    }
    console.log('FOOTBALL_REAL_WEB_KEY_' + (requireTravel ? 'MOVE' : 'INPUT') + '_OK',
      key, axis, 'distance=' + distance.toFixed(2), 'samples=' + keySamples.length);
    await page.waitForTimeout(120);
  }
  // Require observed movement on both arrow axes, then exercise ALL eight
  // keys against real browser events and the real Godot input vector.
  await expectRealMovement('ArrowUp', 'y', -1, true);
  await expectRealMovement('ArrowRight', 'x', 1, true);
  await expectRealMovement('ArrowDown', 'y', 1);
  await expectRealMovement('ArrowLeft', 'x', -1);
  await expectRealMovement('w', 'y', -1);
  await expectRealMovement('d', 'x', 1);
  await expectRealMovement('s', 'y', 1);
  await expectRealMovement('a', 'x', -1);

  // Software WebGL in hosted Chromium can stall indefinitely on readPixels.
  // A successful scene handshake and clean browser error log are the hard gate;
  // visual PNG evidence is already produced separately by Godot's capture job.
  // Hosted software WebGL stalls on readPixels, sometimes delaying the
  // NEXT navigation for tens of seconds. Actual visual evidence is captured
  // by the native Godot runner; no extra Chromium GPU readback is required.
  if (process.env.FOOTBALL_CI_OPTIONAL_WEB_SCREENSHOT === '1') {
    await page.screenshot({ path: resolve(output, 'real-web-kickoff.png'), timeout: 4000 })
      .catch((error) => console.warn('Optional software-WebGL screenshot unavailable: ' + error.message));
  }
  console.log('CHESS_FOOTBALL_REAL_WEB_READY OK');

  // Ordinary XI boot MUST install the complete Dense outfield from PCK.
  // No localhost art preview flag is set for this boot.
  await page.goto('about:blank');
  const denseCacheReceipt = page.waitForEvent('console', {
    predicate: line => line.text().includes('FOOTBALL_DENSE_VISUAL_CACHE_READY'),
    timeout: 90000
  });
  const liveDenseReceipt = page.waitForEvent('console', {
    predicate: line => line.text().includes('FOOTBALL_XI_DENSE_LIVE_INSTALLED clubs=2 outfield=20 directions=5 kicks=4 falls=2 source=pck'),
    timeout: 90000
  });
  await page.goto(url + '#football-ci-eleven=1', {waitUntil: 'domcontentloaded', timeout: 30000});
  const cacheLine = (await denseCacheReceipt).text();
  await liveDenseReceipt;
  const cacheCounts = cacheLine.match(/tones=(\d+) rear_sources=(\d+) numbered=(\d+) ms=(\d+)/);
  if (!cacheCounts || Number(cacheCounts[1]) < 40 || Number(cacheCounts[2]) !== 96 || Number(cacheCounts[3]) < 960) {
    throw new Error('Dense visual cache incomplete before XI play: ' + cacheLine);
  }
  console.log(cacheLine);
  await page.waitForFunction(() => window.__chessFootballWebReady === true, null, {timeout: 60000});
  const held = await page.evaluate(() => ({hero: window.__chessFootballHeroV5Receipts.length, oldActions: window.__chessFootballActionPoseReceipts.length}));
  if (held.hero || held.oldActions || failures.length) {
    throw new Error('Legacy overlay entered live Dense XI: ' + JSON.stringify(held) + ' ' + failures.slice(0, 8).join('; '));
  }
  console.log('FOOTBALL_XI_REAL_WEB_DENSE_LIVE_OK clubs=2 outfield=20 source=pck');
  // Drive the ordinary Dense XI boot (no localhost legacy preview flag).
  if (await page.locator('canvas').count() === 0) {
    throw new Error('Dense XI Web runtime reported ready without canvas');
  }
  // The first 5v5 boot already exercised Playwright's real canvas.click.
  // After a full WASM reboot in software WebGL, locator.click can hang in
  // actionability/scroll checks during ReadPixels GPU stalls despite a real,
  // visible canvas. Send a real browser pointer click directly, without
  // waiting for a visual GPU readback. Never synthesize Godot Input actions.
  await page.mouse.click(500, 370);
  await page.waitForFunction(
    () => document.activeElement?.tagName === 'CANVAS',
    null, { timeout: 10000 }
  );
  await page.waitForFunction(
    () => window.__chessFootballInputSamples.some((sample) =>
      sample.playable && sample.team_size === 11 && sample.team_players === 22 &&
      sample.pitch_width === 4000 && sample.pitch_height === 2600),
    null, { timeout: 60000 }
  );
  // Native endurance tests cover tactics and restarts; here confirm browser
  // input drives a real player on the full-size XI pitch as well.
  await expectRealMovement('ArrowRight', 'x', 1, true);

  // The reported cropped touchline was seen in a 1500x788 BROWSER, not
  // just in native Godot. Keep the actual XI WASM running while resizing.
  // Godot's exported project launches in fullscreen, where Chromium rejects
  // window resizing at the protocol level. A real user first leaves
  // fullscreen to resize; do that here without rebooting the match.
  const wasFullscreen = await page.evaluate(async () => {
    const hadFullscreen = Boolean(document.fullscreenElement);
    if (hadFullscreen) await document.exitFullscreen();
    return hadFullscreen;
  });
  await page.waitForFunction(() => !document.fullscreenElement, null, { timeout: 10000 });
  console.log('FOOTBALL_XI_WEB_RESIZE_EXIT_FULLSCREEN', wasFullscreen);
  await page.setViewportSize({ width: 1500, height: 788 });
  await page.waitForFunction(() => {
    const canvas = document.querySelector('canvas');
    if (!canvas) return false;
    const rect = canvas.getBoundingClientRect();
    return innerWidth === 1500 && innerHeight === 788 &&
      Math.abs(rect.width - innerWidth) <= 2 &&
      Math.abs(rect.height - innerHeight) <= 2;
  }, null, { timeout: 15000 });
  const resizeGeometry = await page.evaluate(() => {
    const rect = document.querySelector('canvas').getBoundingClientRect();
    return {
      x: rect.x, y: rect.y, width: rect.width, height: rect.height,
      scrollWidth: document.documentElement.scrollWidth,
      scrollHeight: document.documentElement.scrollHeight,
      viewWidth: innerWidth, viewHeight: innerHeight,
    };
  });
  if (Math.abs(resizeGeometry.x) > 2 || Math.abs(resizeGeometry.y) > 2 ||
      resizeGeometry.scrollWidth > 1502 || resizeGeometry.scrollHeight > 790) {
    throw new Error('XI Godot Web canvas cropped or overflowed after 1500x788 resize: ' +
      JSON.stringify(resizeGeometry));
  }
  // A fitted canvas that cannot take a real physical keyboard event is
  // still broken, so verify the exported XI match remains playable.
  await page.mouse.click(500, 370);
  await expectRealMovement('ArrowRight', 'x', 1);
  console.log('FOOTBALL_XI_REAL_WEB_1500X788_OK canvas=fills_browser keyboard=1 resized_in_place=1');
  if (failures.length) throw new Error('XI Web runtime errors: ' + failures.slice(0, 8).join('\\n'));
  // Chromium software-WebGL can stall ReadPixels for many seconds. Do NOT
  // request an optional screenshot before the real-key autoplay: a GPU
  // readback stall can strand keyboard focus or leave a stale gameplay
  // receipt exactly when the next Q/E/F key is delivered.
  console.log('FOOTBALL_XI_REAL_WEB_OK players=22 pitch=4000x2600');

  // Real XI browser autoplay: use the exported WASM's own sampled ball and
  // selected-player coordinates to choose the next keyboard action. This is
  // deliberately NOT Godot Input.action_press nor mock movement. Only the
  // loopback-local CI diagnostic reports what the genuine game observed.
  const lastXi = async () => page.evaluate(() => {
    // A goal, throw-in or kickoff can become active between Playwright's
    // waitForFunction and evaluate calls. Preserve the last real PLAYABLE
    // observation; never mistake a legitimate restart for a null sample.
    const samples = window.__chessFootballInputSamples || [];
    for (let i = samples.length - 1; i >= 0; i--) {
      if (samples[i].team_size === 11 && samples[i].playable) return samples[i];
    }
    return null;
  });
  const observedInput = async (previousClock, test, label) => {
    await page.waitForFunction(
      ({ previousClock, test }) => {
        const samples = window.__chessFootballInputSamples || [];
        return samples.some(s => s.team_size === 11 && s.playable &&
          Number(s.match_clock) > previousClock + 0.04 &&
          (test.key ? Number(s[test.axis]) * test.sign >= 0.75 :
            Number(s[test.counter]) > test.before));
      },
      { previousClock, test }, { timeout: 30000 }
    ).catch(async error => {
      const context = await page.evaluate(() => ({
        focus: document.activeElement?.tagName,
        last: (window.__chessFootballInputSamples || []).slice(-6).map(s => ({
          playable: s.playable, clock: s.match_clock,
          q: s.key_q, e: s.key_e, f: s.key_f, pass: s.key_pass
        }))
      })).catch(() => null);
      throw new Error('XI real-browser bot did not observe ' + label + ': ' +
        error.message + ' context=' + JSON.stringify(context));
    });
  };
  // Drive against the latest observed loose ball / CPU carrier. When our
  // team carries, move toward the attacking goal instead of a scripted spot.
  const opening = await lastXi();
  if (!opening || !Number.isFinite(opening.match_clock)) {
    throw new Error('XI browser autoplay has no live in-game sample');
  }
  const bot = { kind: 'real_chromium_godot_xi_autoplay_not_user_telemetry',
    art_mode: 'public_dense_pck',
    start_clock: opening.match_clock, moves: [], actions: [],
    sampled_control_changes: 0, sampled_carrier_teams: [], saw_sprint: false };
  let lastPlayer = opening.player_id;
  for (let step = 0; step < 6; step++) {
    await page.waitForFunction(() => {
      const s = window.__chessFootballInputSamples.at(-1);
      return s?.team_size === 11 && s.playable;
    }, null, { timeout: 30000 });
    const before = await lastXi();
    const targetX = before.carrier_team === 0 ? 3900 : before.ball_x;
    const targetY = before.carrier_team === 0 ? 1300 : before.ball_y;
    const diffX = targetX - before.x;
    const diffY = targetY - before.y;
    const axis = Math.abs(diffX) >= Math.abs(diffY) ? 'dx' : 'dy';
    const sign = axis === 'dx' ? Math.sign(diffX) || 1 : Math.sign(diffY) || 1;
    let key = axis === 'dx' ? (sign > 0 ? 'd' : 'a') : (sign > 0 ? 's' : 'w');
    // One deliberate counter-steer checks that a fast change of direction
    // is honored rather than the player continuing on a stale AI path.
    if (step === 4) key = { a: 'd', d: 'a', s: 'w', w: 's' }[key];
    const expectedSign = key === 'd' || key === 's' ? 1 : -1;
    const expectedAxis = key === 'a' || key === 'd' ? 'dx' : 'dy';
    const sprint = step === 2 || step === 3;
    if (sprint) await page.keyboard.down('Shift');
    await page.keyboard.down(key);
    try {
      await observedInput(before.match_clock, { key, axis: expectedAxis, sign: expectedSign },
        'direction ' + key);
      await page.waitForFunction(
        start => (window.__chessFootballInputSamples.at(-1)?.match_clock || 0) >= start + 0.16,
        before.match_clock, { timeout: 30000 }
      );
      const now = await lastXi();
      if (now?.sprinting) bot.saw_sprint = true;
      bot.moves.push({
        key, sprint, clock: Number(now?.match_clock || 0), player_id: now?.player_id,
        ball_team: now?.carrier_team, x: now?.x, y: now?.y,
        dx: now?.dx, dy: now?.dy,
      });
      if (now?.player_id !== lastPlayer) bot.sampled_control_changes++;
      lastPlayer = now?.player_id;
      if (!bot.sampled_carrier_teams.includes(now?.carrier_team))
        bot.sampled_carrier_teams.push(now?.carrier_team);
    } finally {
      await page.keyboard.up(key);
      if (sprint) await page.keyboard.up('Shift');
    }
  }
  // Q/E/F/Space MUST be received by the actual GDScript physics loop,
  // not just the DOM keydown handler. Holding until a new receipt survives
  // software-WebGL frame delays without inventing any in-game input.
  for (const [key, counter] of [
    ['q', 'key_q'], ['e', 'key_e'], ['f', 'key_f'], ['Space', 'key_pass']
  ]) {
    // A restart can begin between the last move and the action. Require a
    // NEW playable physics observation, not an old sample left in the ring
    // by a stalled software renderer. The key must still be received in the
    // actual Godot GDScript loop; this does not simulate or acknowledge it.
    const priorClock = await page.evaluate(() =>
      Number(window.__chessFootballInputSamples.at(-1)?.match_clock || 0));
    await page.waitForFunction(start => {
      const s = window.__chessFootballInputSamples.at(-1);
      return s?.team_size === 11 && s.playable &&
        Number(s.match_clock) > start + 0.05;
    }, priorClock, { timeout: 45000 });
    if (await page.evaluate(() => document.activeElement?.tagName !== 'CANVAS')) {
      await page.mouse.click(500, 370);
      await page.waitForFunction(() =>
        document.activeElement?.tagName === 'CANVAS', null, { timeout: 10000 });
    }
    const before = await lastXi();
    if (!before || !Number.isFinite(before[counter])) {
      throw new Error('XI bot missing pre-' + key + ' playable action receipt');
    }
    await page.keyboard.down(key);
    try {
      await observedInput(before.match_clock, { counter, before: before[counter] }, 'action ' + key);
    } finally {
      await page.keyboard.up(key);
    }
    // The real game may enter a restart immediately after the keypress.
    // Find the actual Godot receipt, not an unrelated newest non-playable
    // sample; keep it meaningful even if the next frame starts a set-piece.
    const after = await page.evaluate(({ counter, before }) => {
      const samples = window.__chessFootballInputSamples || [];
      for (let i = samples.length - 1; i >= 0; i--) {
        if (samples[i].team_size === 11 && samples[i].playable &&
            Number(samples[i][counter]) > before) return samples[i];
      }
      return null;
    }, { counter, before: before[counter] });
    if (!after) throw new Error('XI bot lost Godot receipt after ' + key);
    bot.actions.push({ key, counter, from: before[counter], to: after[counter] });
  }
  const ending = await lastXi();
  bot.end_clock = ending?.match_clock;
  bot.match_seconds = Number((bot.end_clock - bot.start_clock).toFixed(3));
  if (bot.moves.length !== 6 || bot.actions.length !== 4 ||
      !bot.moves.every(m => Number.isFinite(m.clock) &&
        Number.isFinite(m.x) && Number.isFinite(m.y)) ||
      bot.match_seconds < 1.2 || !bot.saw_sprint ||
      bot.actions.some(a => a.to <= a.from) || failures.length) {
    throw new Error('XI browser autoplay failed real-input continuity: ' + JSON.stringify(bot) +
      ' failures=' + failures.slice(0, 5).join('; '));
  }
  writeFileSync(resolve(output, 'xi-real-browser-autoplay.json'), JSON.stringify(bot, null, 2) + '\n');
  console.log('FOOTBALL_XI_REAL_BROWSER_AUTOPLAY_OK moves=6 action_receipts=4' +
    ' game_seconds=' + bot.match_seconds + ' sprint=1');
  const liveOverlays = await page.evaluate(() => ({
    hero: window.__chessFootballHeroV5Receipts.length,
    oldActions: window.__chessFootballActionPoseReceipts.length,
    kicks: window.__chessFootballDenseKicksInstalled,
    diagonal: window.__chessFootballDenseDiagonalInstalled,
  }));
  if (liveOverlays.hero || liveOverlays.oldActions || liveOverlays.kicks ||
      liveOverlays.diagonal || failures.length) {
    throw new Error('Late legacy overlay entered live Dense XI: ' +
      JSON.stringify(liveOverlays) + ' ' + failures.slice(0, 8).join('; '));
  }
  console.log('FOOTBALL_XI_DENSE_LIVE_GAMEPLAY_OK moves=6 action_receipts=4 legacy_overlays=0');
  // Only now reboot into the historical localhost art preview for its
  // independent loader contracts. Gameplay above exercised the public art.
  // Keep testing the exact candidate assets in the same WASM, with an
  // explicit localhost-only preview opt-in that cannot enable live staging.
  await page.goto('about:blank');
  await page.addInitScript(() => { window.__chessFootballPartialArtPreview = true; });
  await page.goto(url + '#football-ci-eleven=1', {
    waitUntil: 'domcontentloaded', timeout: 30000
  });
  await page.waitForFunction(() => window.__chessFootballWebReady === true, null, { timeout: 60000 });
  if (await page.locator('canvas').count() === 0) {
    throw new Error('XI Web runtime reported ready without canvas');
  }
  // A SHA/CORS-valid HTTP response alone does NOT prove installed sprites.
  // Require a CI-only receipt from the real XI Godot WASM presenter, emitted
  // only after ALL eight R2 action sheets replace the real team sprite banks.
  // If a browser silently falls back to old art, the required gate fails.
  try {
    await page.waitForFunction(
      () => window.__chessFootballActionPoseReceipts.some((receipt) =>
        receipt.team_size === 11 && receipt.sheets === 8),
      null, { timeout: 60000 }
    );
  } catch (error) {
    // Keep the strict installed-sprites gate; a 200 response is not proof.
    // A hung software-WebGL renderer must not stall CI diagnostics forever.
    const diagnostic = await Promise.race([
      page.evaluate(() => ({
        webReady: window.__chessFootballWebReady === true,
        canvasPresent: Boolean(document.querySelector('canvas')),
        actionPoseReceipts: Array.isArray(window.__chessFootballActionPoseReceipts)
          ? window.__chessFootballActionPoseReceipts.slice(-8) : null,
        heroV5Receipts: Array.isArray(window.__chessFootballHeroV5Receipts)
          ? window.__chessFootballHeroV5Receipts.slice(-4) : null,
      })).catch((probeError) => ({ probeError: String(probeError.message || probeError) })),
      new Promise((resolve) => setTimeout(() =>
        resolve({ probeError: 'WebGL diagnostic timed out after 5s' }), 5000)),
    ]);
    console.error('FOOTBALL_XI_WEB_ACTION_POSE_RECEIPT_TIMEOUT', JSON.stringify(diagnostic));
    throw error;
  }
  console.log('FOOTBALL_XI_REAL_WEB_ACTION_POSES_INSTALLED_OK teams=2 actions=4 sheets=8');
  // HTTP 200 by itself is not enough: actual Godot WASM must install all
  // four V5 banks into 20 outfield SpriteFrames before continuing.
  try {
    await page.waitForFunction(
      () => window.__chessFootballHeroV5Receipts.some((receipt) =>
        receipt.team_size === 11 && receipt.sheets === 4),
      null, { timeout: 60000 }
    );
  } catch (error) {
    console.log('FOOTBALL_WEB_CI_HERO_V5_RECEIPTS',
      JSON.stringify(await page.evaluate(() => window.__chessFootballHeroV5Receipts)));
    throw error;
  }
  console.log('FOOTBALL_XI_REAL_WEB_HERO_V5_INSTALLED_OK clubs=2 families=2 sheets=4');
  await page.waitForFunction(() => window.__chessFootballDenseKicksInstalled === true, null, {timeout: 60000});
  console.log('FOOTBALL_XI_REAL_WEB_DENSE_KICKS_INSTALLED_OK clubs=2 sheets=4 frames=16');
  await page.waitForFunction(() => window.__chessFootballDenseDiagonalInstalled === true, null, {timeout: 60000});
  console.log('FOOTBALL_XI_REAL_WEB_DENSE_DIAGONAL_INSTALLED_OK clubs=2 sheets=2 frames=24');
  const bundled = new Set(messages.flatMap(message => {
    const match = message.match(/FOOTBALL_ATLAS bundled_verified file=([a-z0-9_]+\.webp)/);
    return match ? [match[1]] : [];
  }));
  if (process.env.FOOTBALL_CI_KEEPER_R2_BRIDGE === '1' && (bundled.size !== 10 || failures.length)) {
    throw new Error('Expected ten SHA-verified bundled V5/dense sheets and zero runtime failures: ' + JSON.stringify([...bundled]) + ' ' + failures.slice(0, 8).join('; '));
  }
  console.log('FOOTBALL_XI_BUNDLED_ATLASES_OK sheets=' + bundled.size);
  const keeperFootFiles = new Set(messages.flatMap(message => {
    const match = message.match(/FOOTBALL_KEEPER_FOOT_PCK_VERIFIED file=([a-z0-9_]+\.webp)/);
    return match ? [match[1]] : [];
  }));
  if (process.env.FOOTBALL_CI_KEEPER_R2_BRIDGE === '1') {
    for (const team of ['fc_matthias', 'real_enroque']) {
      if (!keeperFootFiles.has(team + '_keeper_foot_distribution_candidate_v1.webp')) {
        throw new Error('Missing keeper foot PCK verification for ' + team);
      }
    }
    if (!messages.some(message => message.includes('FOOTBALL_KEEPER_FOOT_LIVE_INSTALLED clubs=2 frames=4'))) {
      throw new Error('Actual XI Web keeper foot bank was not installed');
    }
    console.log('FOOTBALL_XI_WEB_KEEPER_FOOT_INSTALLED_OK clubs=2');
    const keeperDiveFiles = new Set(messages.flatMap(message => {
      const match = message.match(/FOOTBALL_KEEPER_DIVE_PCK_VERIFIED file=([a-z0-9_]+\.webp)/);
      return match ? [match[1]] : [];
    }));
    for (const team of ['fc_matthias', 'real_enroque']) {
      for (const action of ['dive', 'land_belly', 'land_side', 'land_roll']) {
        if (!keeperDiveFiles.has(team + '_keeper_' + action + '_v1.webp')) {
          throw new Error('Missing keeper dive PCK verification for ' + team + ':' + action);
        }
      }
    }
    if (!messages.some(message => message.includes('FOOTBALL_KEEPER_DIVE_LIVE_INSTALLED clubs=2 rows=8'))) {
      throw new Error('Actual XI Web keeper dive bank was not installed');
    }
    console.log('FOOTBALL_XI_WEB_KEEPER_DIVE_INSTALLED_OK clubs=2 rows=8');
    if (!messages.some(message => message.includes('FOOTBALL_KEEPER_RECOVERY_LIVE_INSTALLED clubs=2 rows=4'))) {
      throw new Error('Actual XI Web keeper bridge and recovery bank was not installed');
    }
    console.log('FOOTBALL_XI_WEB_KEEPER_RECOVERY_INSTALLED_OK clubs=2 rows=4');
    if (!messages.some(message => message.includes('FOOTBALL_KEEPER_PREPARATION_LIVE_INSTALLED clubs=2 rows=2'))) {
      throw new Error('Actual XI Web keeper preparation bank was not installed');
    }
    console.log('FOOTBALL_XI_WEB_KEEPER_PREPARATION_INSTALLED_OK clubs=2 rows=2');
  }
  // Only AFTER the gameplay gate: an optional ReadPixels screenshot must
  // never block or invalidate the real input assertions.
  await page.screenshot({ path: resolve(output, 'real-web-xi-kickoff.png'), timeout: 4000 })
    .catch((error) => console.warn('Optional XI software-WebGL screenshot unavailable: ' + error.message));

} catch (error) {
  if (page) await page.screenshot({ path: resolve(output, 'real-web-failure.png'), timeout: 10000 }).catch(() => {});
  console.error('REAL GODOT WEB BOOT FAILURE:', String(error));
  console.error('Runtime errors:\n' + failures.slice(-25).join('\n'));
  console.error('Browser console:\n' + messages.slice(-60).join('\n'));
  process.exitCode = 1;
} finally {
  await browser?.close().catch(() => {});
  await new Promise((ok) => server.close(ok));
}

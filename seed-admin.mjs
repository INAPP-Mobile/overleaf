// Seed the first Overleaf admin through upstream's own launchpad
// endpoint (POST /launchpad/register_admin), so the public
// /launchpad page is closed as soon as the instance comes up.
// Idempotent: a 403 "admin user already exists" is success.
//
// Talks to the web service directly on 127.0.0.1:4000, bypassing
// nginx, with forwarded proto/host headers: without them the web
// service 302-redirects to the https site URL and there is no
// CSRF token to read (proven on e2e — a bare 302 must not be
// mistaken for "admin exists"; only a redirect to /login is).

const BASE = 'http://127.0.0.1:4000'
const email = process.env.ADMIN_EMAIL || 'admin@overleaf.local'
const password = process.env.ADMIN_PASSWORD
const publicDomain = process.env.RAILWAY_PUBLIC_DOMAIN || 'localhost'
const fwdHeaders = {
  'x-forwarded-proto': 'https',
  'x-forwarded-host': publicDomain,
  host: publicDomain,
}

if (!password) {
  console.log('ADMIN_PASSWORD unset; skipping admin seed')
  process.exit(0)
}

const sleep = ms => new Promise(r => setTimeout(r, ms))
const deadline = Date.now() + 15 * 60 * 1000

while (Date.now() < deadline) {
  try {
    const page = await fetch(`${BASE}/launchpad`, {
      redirect: 'manual',
      headers: fwdHeaders,
    })
    if (page.status === 302) {
      const loc = page.headers.get('location') || ''
      if (loc.includes('/login')) {
        console.log('admin already exists; nothing to seed')
        process.exit(0)
      }
      throw new Error(`launchpad redirect to ${loc}`)
    }
    if (page.status !== 200) throw new Error(`launchpad HTTP ${page.status}`)
    const html = await page.text()
    const csrf = html.match(/name="ol-csrfToken"[^>]*content="([^"]+)"/)?.[1]
    if (!csrf) throw new Error('csrf token not found on launchpad page')
    const cookies = (page.headers.getSetCookie?.() || [])
      .map(c => c.split(';')[0])
      .join('; ')
    const res = await fetch(`${BASE}/launchpad/register_admin`, {
      method: 'POST',
      headers: {
        ...fwdHeaders,
        'content-type': 'application/json',
        'x-csrf-token': csrf,
        cookie: cookies,
      },
      body: JSON.stringify({ email, password }),
    })
    if (res.status === 200) {
      console.log(`seeded admin ${email}`)
      process.exit(0)
    }
    if (res.status === 403) {
      console.log('admin already exists; nothing to seed')
      process.exit(0)
    }
    throw new Error(`register_admin HTTP ${res.status}: ${await res.text()}`)
  } catch (err) {
    console.log(`waiting for web service (${err.message})`)
    await sleep(5000)
  }
}
console.log('gave up seeding admin after 15 minutes; use /launchpad manually')

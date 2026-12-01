// Browser E2E of the ZANGAR login theme on REAL Keycloak flows: screenshots (mobile/desktop, light/dark, ru/kk/en) and an
// axe-core accessibility check per screen. Output dir: SHOTS_DIR (default ../../docs/screenshots).
// Env: KC_URL, KC_REALM, KC_ADMIN_USER, KC_ADMIN_PASSWORD. Run: node screens.js
const { chromium } = require("playwright");
const { AxeBuilder } = require("@axe-core/playwright");
const crypto = require("crypto");
const fs = require("fs");
const path = require("path");

const KC = process.env.KC_URL || "http://localhost:8180";
const REALM = process.env.KC_REALM || "zangar-local";
const OUT = process.env.SHOTS_DIR || path.resolve(__dirname, "../../docs/screenshots");
const OTP_SECRET = "e2e-" + crypto.randomBytes(8).toString("hex");
fs.mkdirSync(OUT, { recursive: true });

const b64u = (b) => Buffer.from(b).toString("base64url");
const pkce = () => { const v = b64u(crypto.randomBytes(40)); return [v, b64u(crypto.createHash("sha256").update(v).digest())]; };
const authUrl = (client, redirect, extra = "") => `${KC}/realms/${REALM}/protocol/openid-connect/auth?client_id=${client}&response_type=code&scope=openid&redirect_uri=${encodeURIComponent(redirect)}&state=s&nonce=n&code_challenge=${pkce()[1]}&code_challenge_method=S256${extra}`;

async function admin(method, p, body) {
  const tok = (await (await fetch(`${KC}/realms/master/protocol/openid-connect/token`, { method: "POST",
    body: new URLSearchParams({ grant_type: "password", client_id: "admin-cli", username: process.env.KC_ADMIN_USER, password: process.env.KC_ADMIN_PASSWORD }) })).json()).access_token;
  const r = await fetch(`${KC}${p}`, { method, headers: { Authorization: `Bearer ${tok}`, "Content-Type": "application/json" }, body: body ? JSON.stringify(body) : undefined });
  const t = await r.text();
  return { status: r.status, body: t ? (t[0] === "{" || t[0] === "[" ? JSON.parse(t) : t) : null };
}
async function user(roles, { otp = false } = {}) {
  const phone = "+7701" + String(Math.floor(Math.random() * 1e7)).padStart(7, "0");
  const name = "e2e-" + crypto.randomBytes(4).toString("hex");
  const password = crypto.randomBytes(12).toString("base64url");
  const credentials = [{ type: "password", value: password, temporary: false }];
  if (otp) credentials.push({ type: "otp", secretData: JSON.stringify({ value: OTP_SECRET }), credentialData: JSON.stringify({ subType: "totp", digits: 6, period: 30, algorithm: "HmacSHA1" }) });
  const c = await admin("POST", `/admin/realms/${REALM}/users`, { username: name, enabled: true, credentials, attributes: { phone_number: [phone], phone_number_verified: ["true"] } });
  if (c.status !== 201) throw new Error("create user " + c.status);
  const id = (await admin("GET", `/admin/realms/${REALM}/users?username=${name}&exact=true`)).body[0].id;
  for (const r of roles) await admin("POST", `/admin/realms/${REALM}/users/${id}/role-mappings/realm`, [(await admin("GET", `/admin/realms/${REALM}/roles/${r}`)).body]);
  return { id, name, password, phone };
}
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
async function smsCode(phone) {
  for (let i = 0; i < 20; i++) {
    const tok = (await (await fetch(`${KC}/realms/master/protocol/openid-connect/token`, { method: "POST",
      body: new URLSearchParams({ grant_type: "password", client_id: "admin-cli", username: process.env.KC_ADMIN_USER, password: process.env.KC_ADMIN_PASSWORD }) })).json()).access_token;
    const r = await fetch(`${KC}/realms/${REALM}/zangar-test-sms/last?phone=${encodeURIComponent(phone)}`, { headers: { Authorization: `Bearer ${tok}` } });
    if (r.status === 200) return (await r.json()).text.match(/(\d{6})/)[1];
    await sleep(250);
  }
  throw new Error("no sms");
}
function totp(secret, at = Date.now()) {
  const c = Buffer.alloc(8); c.writeBigUInt64BE(BigInt(Math.floor(at / 30000)));
  const h = crypto.createHmac("sha1", Buffer.from(secret)).update(c).digest(); const o = h[19] & 15;
  return String((h.readUInt32BE(o) & 0x7fffffff) % 1e6).padStart(6, "0");
}

const results = [];
const profiles = {
  "mobile-light": { viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true, colorScheme: "light" },
  "mobile-dark": { viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true, colorScheme: "dark" },
  "desktop-light": { viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1, colorScheme: "light" },
  "desktop-dark": { viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1, colorScheme: "dark" },
};

async function shot(page, name, profile) {
  await page.waitForLoadState("networkidle");
  await page.screenshot({ path: path.join(OUT, `${name}.${profile}.png`), fullPage: false });
}
async function axe(page, name) {
  const r = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21aa"]).analyze();
  const bad = r.violations.filter((v) => ["serious", "critical"].includes(v.impact));
  results.push({ screen: name, violations: bad.map((v) => `${v.id} (${v.impact}) x${v.nodes.length}`) });
  return bad;
}

(async () => {
  const browser = await chromium.launch();
  const consumer = await user(["consumer"]);
  const biz = await user(["business"]);
  const op = await user(["control"], { otp: true });
  const stranger = await user(["consumer"]);

  // Screen scenarios are driven through real flows; each returns after reaching the screen to capture.
  const scenarios = {
    "01-phone": async (page) => { await page.goto(authUrl("zangar-client", "zangar://callback")); await page.waitForSelector("#phone"); },
    "02-code": async (page) => { await page.goto(authUrl("zangar-client", "zangar://callback")); await page.fill("#phone", consumer.phone); await page.click("button[type=submit]"); await page.waitForSelector("#code"); },
    "03-resend-timer": async (page) => { await page.goto(authUrl("zangar-client", "zangar://callback")); await page.fill("#phone", consumer.phone + ""); await page.click("button[type=submit]"); await page.waitForSelector("#resend:disabled"); },
    "04-error-invalid-code": async (page) => { await page.goto(authUrl("zangar-client", "zangar://callback")); await page.fill("#phone", consumer.phone); await page.click("button[type=submit]"); await page.waitForSelector("#code"); await page.fill("#code", "000000"); await page.click("#zangar-code-form button[type=submit]"); await page.waitForSelector(".zg-alert-error"); },
    "05-error-invalid-phone": async (page) => { await page.goto(authUrl("zangar-client", "zangar://callback")); await page.fill("#phone", "abc"); await page.click("button[type=submit]"); await page.waitForSelector(".zg-alert-error"); },
    "06-operator-login": async (page) => { await page.goto(authUrl("zangar-control", "zangar-control://callback")); await page.waitForSelector("#username"); },
    "07-operator-totp": async (page) => { await page.goto(authUrl("zangar-control", "zangar-control://callback")); await page.fill("#username", op.name); await page.fill("#password", op.password); await page.click("#kc-login"); await page.waitForSelector("#otp"); },
    "08-access-denied": async (page) => {
      await page.goto(authUrl("zangar-business", "zangar-business://callback")); await page.fill("#phone", stranger.phone); await page.click("button[type=submit]"); await page.waitForSelector("#code");
      await page.fill("#code", await smsCode(stranger.phone)); await page.click("#zangar-code-form button[type=submit]"); await page.waitForSelector(".zg-alert, #kc-error-message, .zg-title");
    },
    "09-session-expired": async (page) => {
      await page.goto(authUrl("zangar-client", "zangar://callback")); await page.waitForSelector("#phone");
      const action = await page.getAttribute("#zangar-phone-form", "action");
      // a stale/unknown execution is what Keycloak answers with its "page expired" screen
      await page.goto(action.replace(/execution=[^&]+/, "execution=00000000-0000-0000-0000-000000000000"));
      await page.waitForSelector("[data-page-id='login-login-page-expired']");
    },
  };

  for (const [pname, opts] of Object.entries(profiles)) {
    for (const [sname, run] of Object.entries(scenarios)) {
      const wanted = ["mobile-light", "desktop-dark"].includes(pname) || ["01-phone", "02-code"].includes(sname);
      if (!wanted) continue;
      const ctx = await browser.newContext({ ...opts, locale: "ru-RU" });
      const page = await ctx.newPage();
      try { await run(page); await shot(page, sname, pname); if (pname === "mobile-light") await axe(page, sname); }
      catch (e) { results.push({ screen: `${sname}.${pname}`, error: String(e).slice(0, 200) }); }
      await ctx.close();
    }
  }
  // languages
  for (const lang of ["kk", "en"]) {
    const ctx = await browser.newContext({ ...profiles["mobile-light"], locale: lang === "kk" ? "kk-KZ" : "en-US" });
    const page = await ctx.newPage();
    await page.goto(authUrl("zangar-client", "zangar://callback", `&kc_locale=${lang}`)); await page.waitForSelector("#phone");
    await shot(page, `10-phone-${lang}`, "mobile-light");
    await ctx.close();
  }
  await browser.close();
  fs.writeFileSync(path.join(OUT, "e2e-results.json"), JSON.stringify(results, null, 2));
  const failed = results.filter((r) => r.error || (r.violations && r.violations.length));
  console.log(JSON.stringify(results, null, 1));
  for (const u of [consumer, biz, op, stranger]) await admin("DELETE", `/admin/realms/${REALM}/users/${u.id}`);
  process.exit(failed.length ? 1 : 0);
})();

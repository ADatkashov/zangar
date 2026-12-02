// Passkey (WebAuthn, usernameless, user verification required) on REAL Keycloak with a Chrome virtual authenticator:
// phone sign-in -> register a passkey (application-initiated action) -> drop the SSO session -> sign in WITH the passkey only
// -> the issued token belongs to the same account. Negative: a different (unregistered) virtual device cannot sign in.
// Env as screens.js. Run: node passkey.js
const { chromium } = require("playwright");
const crypto = require("crypto");

const KC = process.env.KC_URL || "http://localhost:8180";
const REALM = process.env.KC_REALM || "zangar-local";
const REDIRECT = "zangar://callback";
const b64u = (b) => Buffer.from(b).toString("base64url");
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function adminToken() {
  return (await (await fetch(`${KC}/realms/master/protocol/openid-connect/token`, { method: "POST",
    body: new URLSearchParams({ grant_type: "password", client_id: "admin-cli", username: process.env.KC_ADMIN_USER, password: process.env.KC_ADMIN_PASSWORD }) })).json()).access_token;
}
async function admin(method, p, body) {
  const r = await fetch(`${KC}${p}`, { method, headers: { Authorization: `Bearer ${await adminToken()}`, "Content-Type": "application/json" }, body: body ? JSON.stringify(body) : undefined });
  const t = await r.text();
  return { status: r.status, body: t ? (t[0] === "{" || t[0] === "[" ? JSON.parse(t) : t) : null };
}
async function newUser() {
  const phone = "+7701" + String(Math.floor(Math.random() * 1e7)).padStart(7, "0");
  const name = "pk-" + crypto.randomBytes(4).toString("hex");
  const c = await admin("POST", `/admin/realms/${REALM}/users`, { username: name, enabled: true, attributes: { phone_number: [phone], phone_number_verified: ["true"] } });
  if (c.status !== 201) throw new Error("create user " + c.status);
  const id = (await admin("GET", `/admin/realms/${REALM}/users?username=${name}&exact=true`)).body[0].id;
  await admin("POST", `/admin/realms/${REALM}/users/${id}/role-mappings/realm`, [(await admin("GET", `/admin/realms/${REALM}/roles/consumer`)).body]);
  return { id, phone };
}
async function smsCode(phone) {
  for (let i = 0; i < 24; i++) {
    const r = await fetch(`${KC}/realms/${REALM}/zangar-test-sms/last?phone=${encodeURIComponent(phone)}`, { headers: { Authorization: `Bearer ${await adminToken()}` } });
    if (r.status === 200) return (await r.json()).text.match(/(\d{6})/)[1];
    await sleep(250);
  }
  throw new Error("no sms");
}
function pkce() { const v = b64u(crypto.randomBytes(40)); return { v, c: b64u(crypto.createHash("sha256").update(v).digest()) }; }
const authUrl = (p, extra = "") => `${KC}/realms/${REALM}/protocol/openid-connect/auth?client_id=zangar-client&response_type=code&scope=openid&redirect_uri=${encodeURIComponent(REDIRECT)}&state=s&nonce=n&code_challenge=${p.c}&code_challenge_method=S256${extra}`;
async function exchange(code, verifier) {
  const r = await fetch(`${KC}/realms/${REALM}/protocol/openid-connect/token`, { method: "POST",
    body: new URLSearchParams({ grant_type: "authorization_code", client_id: "zangar-client", code, redirect_uri: REDIRECT, code_verifier: verifier }) });
  if (r.status !== 200) throw new Error("token " + r.status + " " + (await r.text()).slice(0, 200));
  return JSON.parse(Buffer.from((await r.json()).access_token.split(".")[1], "base64url").toString());
}

(async () => {
  const log = (m) => console.log(new Date().toISOString().slice(11, 19), m);
  const browser = await chromium.launch();
  const u = await newUser();
  const ctx = await browser.newContext({ locale: "en-US" });
  const page = await ctx.newPage();
  const redirects = [];
  page.on("response", (r) => { const l = r.headers()["location"]; if (l && l.startsWith(REDIRECT)) redirects.push(l); });
  page.on("console", (m) => { if (["error", "warning"].includes(m.type())) console.log("  [browser " + m.type() + "] " + m.text().slice(0, 300)); });
  page.on("pageerror", (e) => console.log("  [pageerror] " + String(e).slice(0, 300)));
  page.on("requestfailed", (r) => console.log("  [requestfailed] " + r.url().slice(0, 140) + " " + (r.failure() || {}).errorText));
  page.on("response", (r) => { if (r.status() >= 400) console.log("  [http " + r.status() + "] " + r.url().slice(0, 160)); });
  const cdp = await ctx.newCDPSession(page);
  await cdp.send("WebAuthn.enable");
  const { authenticatorId } = await cdp.send("WebAuthn.addVirtualAuthenticator", { options: {
    protocol: "ctap2", transport: "internal", hasResidentKey: true, hasUserVerification: true, isUserVerified: true, automaticPresenceSimulation: true } });
  const waitRedirects = async (n) => { for (let i = 0; i < 80 && redirects.length < n; i++) await sleep(250); if (redirects.length < n) throw new Error(`expected ${n} redirects, got ${redirects.length}; url=${page.url()} body=${(await page.textContent("body")).replace(/\s+/g, " ").slice(0, 300)}`); };
  const codeOf = (loc) => new URL(loc.replace("zangar://", "https://x/")).searchParams.get("code");

  // 1) phone sign-in
  const p1 = pkce();
  await page.goto(authUrl(p1)); await page.fill("#phone", u.phone); await page.click("#zangar-phone-form button[type=submit]");
  await page.waitForSelector("#code"); await page.fill("#code", await smsCode(u.phone)); await page.click("#zangar-code-form button[type=submit]");
  await waitRedirects(1);
  const sub1 = (await exchange(codeOf(redirects[0]), p1.v)).sub;
  log("phone sign-in ok, sub=" + sub1.slice(0, 8));

  // 2) register a passkey (application-initiated action, SSO cookie present)
  const p2 = pkce();
  await page.goto(authUrl(p2, "&kc_action=webauthn-register-passwordless"));
  await page.waitForSelector("#registerWebAuthn", { timeout: 20000 });
  log("registration page shown");
  log("registration button: " + JSON.stringify(await page.$$eval("#registerWebAuthn, [id*=egister]", (n) => n.map((e) => e.tagName + "#" + e.id + "[" + (e.type || "") + "]"))));
  await page.click("#registerWebAuthn");
  await sleep(1500);
  log("after click url=" + page.url().slice(0, 120) + " inputs=" + JSON.stringify(await page.$$eval("input", (n) => n.map((e) => e.name + "=" + (e.value || "").slice(0, 20)))));
  await waitRedirects(2);
  const creds = (await cdp.send("WebAuthn.getCredentials", { authenticatorId })).credentials;
  if (creds.length !== 1 || !creds[0].isResidentCredential) throw new Error("virtual authenticator holds no resident credential: " + JSON.stringify(creds.map((c) => c.isResidentCredential)));
  const stored = (await admin("GET", `/admin/realms/${REALM}/users/${u.id}/credentials`)).body.filter((c) => c.type === "webauthn-passwordless");
  if (stored.length !== 1) throw new Error("server stored " + stored.length + " passwordless credentials");
  log("passkey registered (resident, user-verified)");

  // 3) drop the SSO session and sign in with the passkey only
  await ctx.clearCookies();
  const p3 = pkce();
  await page.goto(authUrl(p3)); await page.waitForSelector("#phone");
  await page.click("#kc-select-try-another-way-form button");
  const options = await page.$$eval("button[name=authenticationExecution], a[href*=authenticationExecution], [id^=kc-select-credential]", (n) => n.map((e) => (e.textContent || "").trim().replace(/\s+/g, " ")));
  log("alternatives: " + JSON.stringify(options));
  const pass = page.locator("button[name=authenticationExecution]").filter({ hasNotText: /phone|телефон|sms|ZANGAR Phone/i }).first();
  await pass.click();
  await page.waitForSelector("#authenticateWebAuthnButton, #kc-form-webauthn", { timeout: 20000 });
  if (await page.$("#authenticateWebAuthnButton")) await page.click("#authenticateWebAuthnButton");
  await waitRedirects(3);
  const sub3 = (await exchange(codeOf(redirects[2]), p3.v)).sub;
  if (sub3 !== sub1) throw new Error("passkey signed in a DIFFERENT account");
  log("passkey sign-in ok, same account");

  // 4) negative: a fresh device (no credential) cannot sign in as this user
  await ctx.clearCookies();
  await cdp.send("WebAuthn.removeVirtualAuthenticator", { authenticatorId });
  await cdp.send("WebAuthn.addVirtualAuthenticator", { options: { protocol: "ctap2", transport: "internal", hasResidentKey: true, hasUserVerification: true, isUserVerified: true, automaticPresenceSimulation: true } });
  const before = redirects.length;
  await page.goto(authUrl(pkce())); await page.waitForSelector("#phone"); await page.click("#kc-select-try-another-way-form button");
  await page.locator("button[name=authenticationExecution]").filter({ hasNotText: /phone|телефон|sms|ZANGAR Phone/i }).first().click();
  await page.waitForSelector("#authenticateWebAuthnButton, #kc-form-webauthn", { timeout: 20000 });
  if (await page.$("#authenticateWebAuthnButton")) await page.click("#authenticateWebAuthnButton");
  await sleep(4000);
  if (redirects.length !== before) throw new Error("a device without the credential obtained a code");
  log("device without the credential is refused");

  await admin("DELETE", `/admin/realms/${REALM}/users/${u.id}`);
  await browser.close();
  console.log("PASSKEY E2E OK");
})().catch((e) => { console.error("PASSKEY E2E FAILED:", e.message); process.exit(1); });

// Passkey (WebAuthn, usernameless, user verification required) on REAL Keycloak with a Chrome virtual authenticator:
// phone sign-in -> register a passkey (application-initiated action) -> drop the SSO session -> sign in WITH the passkey only
// -> the issued token belongs to the same account. Then REMOVE the passkey (native delete_credential, re-authentication required, foreign ids refused), the removed key is refused,
// phone sign-in still works, audit events exist. Negative: a different (unregistered) virtual device cannot sign in.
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

  const gotoTolerant = async (url) => { try { await page.goto(url); } catch (e) { if (!/ERR_ABORTED/.test(String(e))) throw e; } };
  // 3b) removal (native `delete_credential` required action, application-initiated). Foreign / unknown credential ids must not delete anything.
  const passkeyId = (await admin("GET", `/admin/realms/${REALM}/users/${u.id}/credentials`)).body.find((c) => c.type === "webauthn-passwordless").id;
  const other = await admin("POST", `/admin/realms/${REALM}/users`, { username: "pk-other-" + crypto.randomBytes(4).toString("hex"), enabled: true,
    credentials: [{ type: "password", value: crypto.randomBytes(12).toString("hex") + "Aa1!", temporary: false }] });
  if (other.status !== 201) throw new Error("create other user " + other.status);
  const otherName = (await admin("GET", `/admin/realms/${REALM}/users?max=5&search=pk-other-`)).body[0];
  const foreignId = (await admin("GET", `/admin/realms/${REALM}/users/${otherName.id}/credentials`)).body[0].id;
  const credCount = async (userId, type) => (await admin("GET", `/admin/realms/${REALM}/users/${userId}/credentials`)).body.filter((c) => c.type === type).length;
  const confirmSel = "#kc-accept, input[name=accept], button[name=accept]";
  for (const [label, id] of [["another user's credential id", foreignId], ["unknown credential id", crypto.randomUUID()]]) {
    const before = redirects.length;
    await gotoTolerant(authUrl(pkce(), `&kc_action=delete_credential:${id}`));   // the app scheme redirect aborts the navigation: that is not a failure
    await sleep(2500);
    if (await page.$(confirmSel)) throw new Error(`delete_credential offered a confirmation for ${label}`);
    const last = redirects.length !== before ? redirects[redirects.length - 1] : "(page shown, no redirect)";
    log(`${label}: ${last.replace(/code=[^&]+/, "code=<redacted>").slice(0, 160)}`);
    if (redirects.length !== before && /kc_action_status=success/.test(last)) throw new Error(`delete_credential succeeded for ${label}`);
  }
  if ((await credCount(otherName.id, "password")) !== 1) throw new Error("another user's credential was removed");
  if ((await credCount(u.id, "webauthn-passwordless")) !== 1) throw new Error("own passkey disappeared on a refused request");
  log("foreign and unknown credential ids delete nothing");

  // re-authentication: a stale session (older than max_age) must sign in again BEFORE the confirmation is shown
  await sleep(3000);
  const beforeReauth = redirects.length;
  await gotoTolerant(authUrl(pkce(), `&kc_action=delete_credential:${passkeyId}&max_age=1`));
  await page.waitForSelector("#phone, #kc-select-try-another-way-form, #authenticateWebAuthnButton, #kc-form-webauthn", { timeout: 20000 });
  if (await page.$(confirmSel)) throw new Error("removal was offered WITHOUT re-authentication (max_age ignored)");
  if ((await credCount(u.id, "webauthn-passwordless")) !== 1) throw new Error("passkey removed before re-authentication");
  log("stale session must re-authenticate before the removal confirmation");
  if (await page.$("#kc-select-try-another-way-form button")) await page.click("#kc-select-try-another-way-form button");
  if (!(await page.$("#authenticateWebAuthnButton, #kc-form-webauthn"))) {
    await page.locator("button[name=authenticationExecution]").filter({ hasNotText: /phone|телефон|sms|ZANGAR Phone/i }).first().click();
    await page.waitForSelector("#authenticateWebAuthnButton, #kc-form-webauthn", { timeout: 20000 });
  }
  if (await page.$("#authenticateWebAuthnButton")) await page.click("#authenticateWebAuthnButton");
  await page.waitForSelector(confirmSel, { timeout: 20000 });
  log("re-authenticated with the passkey, confirmation shown");
  await page.click(confirmSel);
  await waitRedirects(beforeReauth + 1);
  if (!/kc_action_status=success/.test(redirects[redirects.length - 1])) throw new Error("removal did not report success: " + redirects[redirects.length - 1]);
  if ((await credCount(u.id, "webauthn-passwordless")) !== 0) throw new Error("passkey still stored after removal");
  log("passkey removed");

  // the removed key no longer works, even though the device still holds it; phone sign-in (the allowed alternative) still does
  await ctx.clearCookies();
  const stillOnDevice = (await cdp.send("WebAuthn.getCredentials", { authenticatorId })).credentials.length;
  if (stillOnDevice !== 1) throw new Error("test setup: device should still hold its credential, has " + stillOnDevice);
  const afterRemoval = redirects.length;
  await page.goto(authUrl(pkce())); await page.waitForSelector("#phone");
  if (await page.$("#kc-select-try-another-way-form button")) {
    await page.click("#kc-select-try-another-way-form button");
    const passkeyOption = page.locator("button[name=authenticationExecution]").filter({ hasNotText: /phone|телефон|sms|ZANGAR Phone/i });
    if (await passkeyOption.count()) {
      await passkeyOption.first().click();
      await page.waitForSelector("#authenticateWebAuthnButton, #kc-form-webauthn", { timeout: 20000 });
      if (await page.$("#authenticateWebAuthnButton")) await page.click("#authenticateWebAuthnButton");
      await sleep(4000);
      if (redirects.length !== afterRemoval) throw new Error("a REMOVED passkey still signed in");
      log("removed passkey is refused");
    }
  }
  const p5 = pkce();
  await ctx.clearCookies();
  await page.goto(authUrl(p5)); await page.waitForSelector("#phone"); await page.fill("#phone", u.phone); await page.click("#zangar-phone-form button[type=submit]");
  await page.waitForSelector("#code"); await page.fill("#code", await smsCode(u.phone)); await page.click("#zangar-code-form button[type=submit]");
  await waitRedirects(afterRemoval + 1);
  if ((await exchange(codeOf(redirects[redirects.length - 1]), p5.v)).sub !== sub1) throw new Error("phone sign-in after removal reached another account");
  log("phone sign-in still works after the passkey was removed");

  // audit: registration and removal are in the event store, with credential type and id only (no phone, code, token or WebAuthn payload)
  const ev = async (type) => (await admin("GET", `/admin/realms/${REALM}/events?type=${type}&user=${u.id}&max=50`)).body;
  const upd = await ev("UPDATE_CREDENTIAL"), rem = await ev("REMOVE_CREDENTIAL");
  if (!upd.some((e) => (e.details || {}).credential_type === "webauthn-passwordless" && !e.error)) throw new Error("no UPDATE_CREDENTIAL audit event for the registration: " + JSON.stringify(upd).slice(0, 300));
  if (!rem.some((e) => (e.details || {}).credential_type === "webauthn-passwordless" && (e.details || {}).credential_id === passkeyId)) throw new Error("no REMOVE_CREDENTIAL audit event for the removal: " + JSON.stringify(rem).slice(0, 300));
  const dump = JSON.stringify([...upd, ...rem]);
  if (dump.includes(u.phone) || dump.includes(u.phone.slice(-8))) throw new Error("audit events contain the phone number");
  for (const e of [...upd, ...rem]) for (const [k, v] of Object.entries(e.details || {})) if (String(v).length > 120) throw new Error("audit detail " + k + " is unexpectedly long (payload?)");
  log("audit: UPDATE_CREDENTIAL and REMOVE_CREDENTIAL recorded without personal data");
  await admin("DELETE", `/admin/realms/${REALM}/users/${otherName.id}`);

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

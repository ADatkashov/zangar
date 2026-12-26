// The apps' passkey path on REAL Keycloak, with a Chrome virtual authenticator standing in for the phone's sensor:
// native phone sign-in (no browser) -> handoff ticket -> passkey registration WITHOUT a second SMS -> the extra browser
// session is revoked -> sign out -> passkey-first sign-in, no SMS -> list and delete through the apps' endpoints.
// Negative: replayed / foreign / stale tickets, a handoff session minting another ticket, Control, other users' passkeys.
// Env: KC_URL, KC_REALM, and either KC_ADMIN_USER+KC_ADMIN_PASSWORD (local: fresh user, code read from the fake SMS) or
// APP_PHONE+APP_CODE (DEV: a synthetic fixture number with its constant test code; no admin access). Run: node passkey_app.js
const { chromium } = require("playwright");
const crypto = require("crypto");

const KC = process.env.KC_URL || "http://localhost:8180";
const REALM = process.env.KC_REALM || "zangar-local";
const CLIENT = process.env.KC_CLIENT || "zangar-client";
const REDIRECT = `${CLIENT === "zangar-client" ? "zangar" : CLIENT}://callback`;
const DEV = !!process.env.APP_PHONE;
const R = `${KC}/realms/${REALM}`;
const b64u = (b) => Buffer.from(b).toString("base64url");
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const log = (m) => console.log(new Date().toISOString().slice(11, 19), m);
const check = (ok, m) => { if (!ok) throw new Error(m); };

function pkce() {
  const v = b64u(crypto.randomBytes(40));
  return { v, c: b64u(crypto.createHash("sha256").update(v).digest()), state: b64u(crypto.randomBytes(12)), nonce: b64u(crypto.randomBytes(12)) };
}
const claims = (jwt) => JSON.parse(Buffer.from(jwt.split(".")[1], "base64url").toString());
async function token(form) {
  const r = await fetch(`${R}/protocol/openid-connect/token`, { method: "POST", body: new URLSearchParams(form) });
  return { status: r.status, body: await r.json().catch(() => ({})) };
}
async function exchange(code, p) {
  const r = await token({ grant_type: "authorization_code", client_id: CLIENT, code, redirect_uri: REDIRECT, code_verifier: p.v });
  check(r.status === 200, `token ${r.status} ${r.body.error}`);
  return r.body;
}
async function api(method, path, accessToken, body) {
  const headers = {};
  if (accessToken) headers.Authorization = `Bearer ${accessToken}`;
  if (body) headers["Content-Type"] = "application/json";
  const r = await fetch(`${R}${path}`, { method, headers, body: body ? JSON.stringify(body) : undefined });
  const t = await r.text();
  return { status: r.status, body: t && (t[0] === "{" || t[0] === "[") ? JSON.parse(t) : t };
}
async function adminToken() {
  return (await (await fetch(`${KC}/realms/master/protocol/openid-connect/token`, { method: "POST",
    body: new URLSearchParams({ grant_type: "password", client_id: "admin-cli", username: process.env.KC_ADMIN_USER, password: process.env.KC_ADMIN_PASSWORD }) })).json()).access_token;
}
async function admin(method, p, body) {
  const r = await fetch(`${KC}${p}`, { method, headers: { Authorization: `Bearer ${await adminToken()}`, "Content-Type": "application/json" }, body: body ? JSON.stringify(body) : undefined });
  const t = await r.text();
  return { status: r.status, body: t && (t[0] === "{" || t[0] === "[") ? JSON.parse(t) : t };
}
async function newUser() {
  const phone = "+7701" + String(Math.floor(Math.random() * 1e7)).padStart(7, "0");
  const name = "pka-" + crypto.randomBytes(4).toString("hex");
  const c = await admin("POST", `/admin/realms/${REALM}/users`, { username: name, enabled: true, attributes: { phone_number: [phone], phone_number_verified: ["true"] } });
  check(c.status === 201, "create user " + c.status);
  const id = (await admin("GET", `/admin/realms/${REALM}/users?username=${name}&exact=true`)).body[0].id;
  const role = CLIENT === "zangar-client" ? "consumer" : CLIENT.replace("zangar-", "");
  await admin("POST", `/admin/realms/${REALM}/users/${id}/role-mappings/realm`, [(await admin("GET", `/admin/realms/${REALM}/roles/${role}`)).body]);
  return { id, phone };
}
async function smsCode(phone) {
  if (DEV) return process.env.APP_CODE;
  for (let i = 0; i < 24; i++) {
    const r = await fetch(`${R}/zangar-test-sms/last?phone=${encodeURIComponent(phone)}`, { headers: { Authorization: `Bearer ${await adminToken()}` } });
    if (r.status === 200) return (await r.json()).text.match(/(\d{6})/)[1];
    await sleep(250);
  }
  throw new Error("no sms");
}
/** The app's in-app sign-in (ADR-009): no browser, no cookie. */
async function nativeSignIn(phone) {
  const p = pkce();
  const req = await api("POST", "/zangar-native-auth/otp/request", null, { client_id: CLIENT, redirect_uri: REDIRECT, phone, code_challenge: p.c, state: p.state, nonce: p.nonce, scope: "openid" });
  check(req.status === 200, `otp request ${req.status} ${JSON.stringify(req.body)}`);
  const ver = await api("POST", "/zangar-native-auth/otp/verify", null, { txn: req.body.txn, code: await smsCode(phone) });
  check(ver.status === 200, `otp verify ${ver.status} ${JSON.stringify(ver.body)}`);
  return exchange(ver.body.code, p);
}
const authUrl = (p, extra) => `${R}/protocol/openid-connect/auth?` + new URLSearchParams({ client_id: CLIENT, response_type: "code", scope: "openid",
  redirect_uri: REDIRECT, state: p.state, nonce: p.nonce, code_challenge: p.c, code_challenge_method: "S256", ...extra });

(async () => {
  const browser = await chromium.launch();
  const user = DEV ? { phone: process.env.APP_PHONE } : await newUser();
  // A phone, not a desktop: the theme presses the passkey button itself on Android.
  const ctx = await browser.newContext({ colorScheme: process.env.SCHEME || "light", locale: "ru-RU", viewport: { width: 412, height: 915 }, deviceScaleFactor: 2,
    userAgent: "Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Mobile Safari/537.36" });
  const page = await ctx.newPage();
  const redirects = [];
  page.on("response", (r) => { const l = r.headers()["location"]; if (l && l.startsWith(REDIRECT)) redirects.push(l); });
  page.on("pageerror", (e) => log("pageerror " + String(e).slice(0, 200)));
  const cdp = await ctx.newCDPSession(page);
  await cdp.send("WebAuthn.enable");
  const device = { protocol: "ctap2", transport: "internal", hasResidentKey: true, hasUserVerification: true, isUserVerified: true, automaticPresenceSimulation: true };
  const { authenticatorId } = await cdp.send("WebAuthn.addVirtualAuthenticator", { options: device });
  const shot = async (name) => { if (process.env.SHOTS) await page.screenshot({ path: `${process.env.SHOTS}/${name}.png` }); };
  const callback = async (n) => {
    for (let i = 0; i < 120 && redirects.length < n; i++) await sleep(250);
    if (redirects.length < n) { await shot("failure"); throw new Error(`no callback ${n}; url=${page.url().split("?")[0]} text=${(await page.textContent("body")).replace(/\s+/g, " ").slice(0, 300)}`); }
    return Object.fromEntries(new URL(redirects[n - 1].replace(/^[a-z-]+:\/\//, "https://x/")).searchParams);
  };
  const go = async (url) => { try { await page.goto(url); } catch (e) { if (!/ERR_ABORTED|ERR_UNKNOWN_URL_SCHEME/.test(String(e))) throw e; } };

  // 1) first sign-in by SMS, inside the app
  const app = await nativeSignIn(user.phone);
  const sub = claims(app.access_token).sub;
  log("native SMS sign-in ok");
  const before = (await api("GET", "/zangar-passkeys/credentials", app.access_token));
  check(before.status === 200, "list " + before.status);
  if (DEV) for (const k of before.body) await api("DELETE", `/zangar-passkeys/credentials/${k.id}`, app.access_token);   // fixture account: start clean
  else check(before.body.length === 0, "new user has passkeys");

  // 2) register without a second SMS
  const p2 = pkce();
  const handoff = await api("POST", "/zangar-passkeys/handoff", app.access_token, { code_challenge: p2.c });
  check(handoff.status === 200, `handoff ${handoff.status} ${JSON.stringify(handoff.body)}`);
  const registerUrl = authUrl(p2, { kc_action: "webauthn-register-passwordless", zangar_handoff: handoff.body.ticket, ui_locales: "ru" });
  await go(registerUrl);
  await page.waitForSelector("#registerWebAuthn", { timeout: 15000 });
  await shot("1-register");
  check(!(await page.$("#phone")), "registration asked for the phone again");
  await page.click("#registerWebAuthn");
  const c1 = await callback(1);
  check(c1.kc_action_status === "success" && c1.state === p2.state, "registration did not succeed: " + c1.kc_action_status);
  const extra = await exchange(c1.code, p2);
  check(claims(extra.access_token).sub === sub, "registration reached another account");
  check((await api("POST", "/zangar-passkeys/handoff", extra.access_token, { code_challenge: pkce().c })).status === 409, "a handoff session minted another ticket");
  if (claims(extra.access_token).sid !== claims(app.access_token).sid) {
    await fetch(`${R}/protocol/openid-connect/logout`, { method: "POST", body: new URLSearchParams({ client_id: CLIENT, refresh_token: extra.refresh_token }) });
  }
  const list = await api("GET", "/zangar-passkeys/credentials", app.access_token);
  check(list.status === 200 && list.body.length === 1 && list.body[0].created_at > 0, "passkey not listed " + JSON.stringify(list.body));
  const passkeyId = list.body[0].id;
  log("passkey registered without a second SMS, label=" + list.body[0].label);

  // 2b) the ticket is single use: replaying it only reaches the ordinary sign-in screen
  await ctx.clearCookies();
  await go(registerUrl);
  await page.waitForSelector("#phone", { timeout: 30000 });
  check(redirects.length === 1, "a replayed ticket signed in");
  log("replayed ticket refused");
  // a ticket bound to one PKCE challenge is useless with another
  const stolen = await api("POST", "/zangar-passkeys/handoff", app.access_token, { code_challenge: pkce().c });
  await ctx.clearCookies();
  await go(authUrl(pkce(), { zangar_handoff: stolen.body.ticket }));
  await page.waitForSelector("#phone", { timeout: 30000 });
  check(redirects.length === 1, "a ticket worked with a foreign code_challenge");
  log("ticket bound to its PKCE challenge");

  // 3) sign out, then sign in with the passkey only
  await fetch(`${R}/protocol/openid-connect/logout`, { method: "POST", body: new URLSearchParams({ client_id: CLIENT, refresh_token: app.refresh_token }) });
  check((await token({ grant_type: "refresh_token", client_id: CLIENT, refresh_token: app.refresh_token })).status === 400, "refresh token survived logout");
  await ctx.clearCookies();
  const p3 = pkce();
  await go(authUrl(p3, { zangar_passkey: "1", ui_locales: "ru" }));
  const c3 = await callback(2);   // the theme presses the button: no phone, no SMS, no tap on the page
  check(c3.state === p3.state, "state");
  const again = await exchange(c3.code, p3);
  check(claims(again.access_token).sub === sub, "passkey signed in another account");
  log("passkey sign-in ok without SMS, same account");

  // 3b) a browser that still holds the SSO cookie asks for the passkey again instead of signing in silently
  const assertions = (await cdp.send("WebAuthn.getCredentials", { authenticatorId })).credentials[0].signCount;
  const p4 = pkce();
  await go(authUrl(p4, { zangar_passkey: "1" }));
  await callback(3);
  check((await cdp.send("WebAuthn.getCredentials", { authenticatorId })).credentials[0].signCount > assertions, "SSO cookie bypassed the passkey");
  log("SSO cookie does not bypass the passkey");

  // 4) ownership and clients
  if (!DEV) {
    const otherTokens = await nativeSignIn((await newUser()).phone);
    check((await api("DELETE", `/zangar-passkeys/credentials/${passkeyId}`, otherTokens.access_token)).status === 404, "another user deleted the passkey");
    check((await api("GET", "/zangar-passkeys/credentials", otherTokens.access_token)).body.length === 0, "another user sees passkeys");
    log("other users cannot see or delete it");
  }
  check((await api("GET", "/zangar-passkeys/credentials", null)).status === 401, "anonymous list");
  check((await api("GET", "/zangar-passkeys/credentials", again.access_token + "x")).status === 401, "bad signature accepted");

  // 5) delete; the key no longer works even though the device still holds it
  check((await api("DELETE", `/zangar-passkeys/credentials/${passkeyId}`, again.access_token)).status === 204, "delete");
  check((await api("GET", "/zangar-passkeys/credentials", again.access_token)).body.length === 0, "still listed");
  await ctx.clearCookies();
  const n = redirects.length;
  await go(authUrl(pkce(), { zangar_passkey: "1" }));
  await sleep(4000);
  check(redirects.length === n, "a deleted passkey still signed in");
  await shot("2-removed-key");
  log("deleted passkey refused");

  await browser.close();
  console.log("PASSKEY APP E2E OK");
})().catch((e) => { console.error("PASSKEY APP E2E FAILED:", e.message); process.exit(1); });

// The apps' passkey path on REAL Keycloak, with a Chrome virtual authenticator standing in for the phone's sensor:
// native phone sign-in (no browser) -> handoff ticket -> passkey registration WITHOUT a second SMS -> the extra browser
// session is revoked -> sign out -> passkey-first sign-in, no SMS -> list and delete through the apps' endpoints.
// Security: deletion and tickets need a sign-in at most 5 minutes old (waited for real); a ticket only registers a passkey;
// handoff sessions have no roles, cannot delete and are never reused; required actions and role gates still apply.
// Env: KC_URL, KC_REALM, and either KC_ADMIN_USER+KC_ADMIN_PASSWORD (local: fresh user, code read from the fake SMS) or
// APP_PHONE+APP_CODE (DEV: a synthetic fixture number with its constant test code; no admin access). Run: node passkey_app.js
const { chromium } = require("playwright");
const crypto = require("crypto");

const KC = process.env.KC_URL || "http://localhost:8180";
const REALM = process.env.KC_REALM || "zangar-local";
const CLIENT = process.env.KC_CLIENT || "zangar-client";
const redirectOf = (c) => `${c === "zangar-client" ? "zangar" : c}://callback`;
const REDIRECT = redirectOf(CLIENT);
const DEV = !!process.env.APP_PHONE;
const R = `${KC}/realms/${REALM}`;
const STALE_MS = 305_000;   // the server's window is 300 s
const b64u = (b) => Buffer.from(b).toString("base64url");
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const log = (m) => console.log(new Date().toISOString().slice(11, 19), m);
const check = (ok, m) => { if (!ok) throw new Error(m); };

function pkce() {
  const v = b64u(crypto.randomBytes(40));
  return { v, c: b64u(crypto.createHash("sha256").update(v).digest()), state: b64u(crypto.randomBytes(12)), nonce: b64u(crypto.randomBytes(12)) };
}
const claims = (jwt) => JSON.parse(Buffer.from(jwt.split(".")[1], "base64url").toString());
const logout = (t) => fetch(`${R}/protocol/openid-connect/logout`, { method: "POST", body: new URLSearchParams({ client_id: claims(t.access_token).azp, refresh_token: t.refresh_token }) });
const refresh = async (t) => (await token({ grant_type: "refresh_token", client_id: claims(t.access_token).azp, refresh_token: t.refresh_token }));
async function token(form) {
  const r = await fetch(`${R}/protocol/openid-connect/token`, { method: "POST", body: new URLSearchParams(form) });
  return { status: r.status, body: await r.json().catch(() => ({})) };
}
async function exchange(code, p, client = CLIENT) {
  const r = await token({ grant_type: "authorization_code", client_id: client, code, redirect_uri: redirectOf(client), code_verifier: p.v });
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
async function newUser(client = CLIENT) {
  const phone = "+7701" + String(Math.floor(Math.random() * 1e7)).padStart(7, "0");
  const name = "pka-" + crypto.randomBytes(4).toString("hex");
  const c = await admin("POST", `/admin/realms/${REALM}/users`, { username: name, enabled: true, attributes: { phone_number: [phone], phone_number_verified: ["true"] } });
  check(c.status === 201, "create user " + c.status);
  const id = (await admin("GET", `/admin/realms/${REALM}/users?username=${name}&exact=true`)).body[0].id;
  const role = client === "zangar-client" ? "consumer" : client.replace("zangar-", "");
  const rep = (await admin("GET", `/admin/realms/${REALM}/roles/${role}`)).body;
  await admin("POST", `/admin/realms/${REALM}/users/${id}/role-mappings/realm`, [rep]);
  return { id, phone, role: rep };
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
async function nativeSignIn(phone, client = CLIENT) {
  const p = pkce();
  const req = await api("POST", "/zangar-native-auth/otp/request", null, { client_id: client, redirect_uri: redirectOf(client), phone, code_challenge: p.c, state: p.state, nonce: p.nonce, scope: "openid" });
  check(req.status === 200, `otp request ${req.status} ${JSON.stringify(req.body)}`);
  const ver = await api("POST", "/zangar-native-auth/otp/verify", null, { txn: req.body.txn, code: await smsCode(phone) });
  check(ver.status === 200, `otp verify ${ver.status} ${JSON.stringify(ver.body)}`);
  return exchange(ver.body.code, p, client);
}
const authUrl = (p, extra, client = CLIENT) => `${R}/protocol/openid-connect/auth?` + new URLSearchParams({ client_id: client, response_type: "code", scope: "openid",
  redirect_uri: redirectOf(client), state: p.state, nonce: p.nonce, code_challenge: p.c, code_challenge_method: "S256", ...extra });

(async () => {
  const browser = await chromium.launch();
  const user = DEV ? { phone: process.env.APP_PHONE } : await newUser();
  // A phone, not a desktop: the theme presses the passkey button itself on Android.
  const ctx = await browser.newContext({ colorScheme: process.env.SCHEME || "light", locale: "ru-RU", viewport: { width: 412, height: 915 }, deviceScaleFactor: 2,
    userAgent: "Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0 Mobile Safari/537.36" });
  const page = await ctx.newPage();
  const redirects = [];
  page.on("response", (r) => { const l = r.headers()["location"]; if (l && /^zangar[a-z-]*:\/\/callback/.test(l)) redirects.push(l); });
  page.on("pageerror", (e) => log("pageerror " + String(e).slice(0, 200)));
  const cdp = await ctx.newCDPSession(page);
  await cdp.send("WebAuthn.enable");
  const device = { protocol: "ctap2", transport: "internal", hasResidentKey: true, hasUserVerification: true, isUserVerified: true, automaticPresenceSimulation: true };
  let { authenticatorId } = await cdp.send("WebAuthn.addVirtualAuthenticator", { options: device });
  const shot = async (name) => { if (process.env.SHOTS) await page.screenshot({ path: `${process.env.SHOTS}/${name}.png`, mask: [page.locator("input")] }); };   // never a typed code in an artifact
  const go = async (url) => { try { await page.goto(url); } catch (e) { if (!/ERR_ABORTED|ERR_UNKNOWN_URL_SCHEME/.test(String(e))) throw e; } };
  /** Runs [action] and returns the query of the app callback it leads to. */
  const callbackOf = async (action) => {
    const n = redirects.length;
    await action();
    for (let i = 0; i < 120 && redirects.length === n; i++) await sleep(250);
    if (redirects.length === n) { await shot("failure"); throw new Error(`no callback; url=${page.url().split("?")[0]} text=${(await page.textContent("body")).replace(/\s+/g, " ").slice(0, 300)}`); }
    return Object.fromEntries(new URL(redirects[n].replace(/^[a-z-]+:\/\//, "https://x/")).searchParams);
  };
  /** [url] must stop at [selector] without ever reaching the app. */
  const stopsAt = async (url, selector, why) => {
    const n = redirects.length;
    await go(url);
    await page.waitForSelector(selector, { timeout: 30000 }).catch(async () => { await shot("failure"); throw new Error(`${why}: ${selector} not shown; callbacks=${redirects.length - n}`); });
    check(redirects.length === n, why);
  };
  const keys = async (t) => { const r = await api("GET", "/zangar-passkeys/credentials", t.access_token); check(r.status === 200, "list " + r.status); return r.body; };
  const remove = async (t, id) => (await api("DELETE", `/zangar-passkeys/credentials/${id}`, t.access_token)).status;
  const ticketFor = async (t, p) => { const r = await api("POST", "/zangar-passkeys/handoff", t.access_token, { code_challenge: p.c }); check(r.status === 200, `handoff ${r.status} ${JSON.stringify(r.body)}`); return r.body.ticket; };
  const registration = (p, ticket, client = CLIENT) => authUrl(p, { kc_action: "webauthn-register-passwordless", zangar_handoff: ticket, ui_locales: "ru" }, client);
  /** The app's registration: ticket, system browser, one tap; returns the browser session's tokens. */
  const register = async (t, name, { keepCookies = false } = {}) => {
    if (!keepCookies) await ctx.clearCookies();
    const p = pkce();
    await go(registration(p, await ticketFor(t, p)));
    await page.waitForSelector("#registerWebAuthn", { timeout: 15000 });
    if (name) await shot(name);
    check(!(await page.$("#phone")), "registration asked for the phone again");
    const c = await callbackOf(() => page.click("#registerWebAuthn"));
    check(c.kc_action_status === "success" && c.state === p.state, "registration did not succeed: " + c.kc_action_status);
    return exchange(c.code, p);
  };
  const phoneSignIn = async (phone, p, client = CLIENT) => {
    await page.waitForSelector("#phone", { timeout: 30000 });
    await page.fill("#phone", phone);
    await page.click("#zangar-phone-form button[type=submit]");
    await page.waitForSelector("#code", { timeout: 30000 });
    await page.fill("#code", await smsCode(phone));
    return exchange((await callbackOf(() => page.click("#zangar-code-form button[type=submit]"))).code, p, client);
  };

  // 1) first sign-in by SMS, inside the app
  const app = await nativeSignIn(user.phone);
  const sub = claims(app.access_token).sub;
  log("native SMS sign-in ok");
  if (DEV) for (const k of await keys(app)) check(await remove(app, k.id) === 204, "fixture cleanup");   // synthetic account: start clean
  else check((await keys(app)).length === 0, "new user has passkeys");

  // 2) register without a second SMS; the extra browser session is powerless
  const extra = await register(app, "1-register");
  const x = claims(extra.access_token);
  check(x.sub === sub, "registration reached another account");
  const list = await keys(app);
  check(list.length === 1 && list[0].created_at > 0, "passkey not listed " + JSON.stringify(list));
  log("passkey registered without a second SMS, label=" + list[0].label);
  check(x.zangar_handoff === true && !x.roles && !x.realm_access && !Object.keys(x.resource_access || {}).length && !x.aud, "handoff token is not powerless: " + Object.keys(x).join(","));
  check(claims(app.access_token).roles && claims(app.access_token).aud && !claims(app.access_token).zangar_handoff, "the app's own token lost its roles");
  check((await api("POST", "/zangar-passkeys/handoff", extra.access_token, { code_challenge: pkce().c })).status === 409, "a handoff session minted another ticket");
  check(await remove(extra, list[0].id) === 409, "a handoff session deleted a passkey");
  const renewed = await refresh(extra);
  check(renewed.status === 200 && !claims(renewed.body.access_token).roles && !claims(renewed.body.access_token).aud, "refresh gave the handoff session roles");
  log("handoff session: no roles or audience (also after refresh), cannot delete or mint");
  // the browser still holds its cookie: it must not sign anyone in, and asking ends that session
  await stopsAt(authUrl(pkce(), {}), "#phone", "the handoff cookie signed in silently");
  check((await refresh(renewed.body)).status === 400, "the handoff session outlived its discovery");
  log("handoff cookie is never reused for SSO");

  // 2b) the ticket is single use, bound to its PKCE challenge and to passkey registration
  await ctx.clearCookies();
  const p2 = pkce();
  const used = await ticketFor(app, p2);
  await go(registration(p2, used));
  await page.waitForSelector("#registerWebAuthn, #authenticateWebAuthnButton, #kc-error-message, .alert-error", { timeout: 30000 }).catch(() => {});
  await ctx.clearCookies();
  await stopsAt(registration(p2, used), "#phone", "a replayed ticket was accepted");
  log("replayed ticket refused");
  await ctx.clearCookies();
  await stopsAt(registration(pkce(), await ticketFor(app, pkce())), "#phone", "a ticket worked with a foreign code_challenge");
  for (const action of [null, `delete_credential:${list[0].id}`, "UPDATE_PASSWORD"]) {
    await ctx.clearCookies();
    const p = pkce();
    const ticket = await ticketFor(app, p);
    await stopsAt(authUrl(p, { zangar_handoff: ticket, ...(action ? { kc_action: action } : {}) }), "#phone", `a ticket worked for ${action || "a plain sign-in"}`);
  }
  check((await keys(app)).length === 1, "a refused ticket changed the passkeys");
  log("ticket only registers a passkey, only with its PKCE challenge");

  // 3) sign out, then sign in with the passkey only
  await logout(app);
  check((await refresh(app)).status === 400, "refresh token survived logout");
  await ctx.clearCookies();
  const p3 = pkce();
  const c3 = await callbackOf(() => go(authUrl(p3, { zangar_passkey: "1", ui_locales: "ru" })));   // the theme presses the button
  check(c3.state === p3.state, "state");
  let again = await exchange(c3.code, p3);
  const signedInAt = Date.now();
  check(claims(again.access_token).sub === sub && claims(again.access_token).roles, "passkey signed in another account or without roles");
  log("passkey sign-in ok without SMS, same account");
  const assertions = (await cdp.send("WebAuthn.getCredentials", { authenticatorId })).credentials[0].signCount;
  await callbackOf(() => go(authUrl(pkce(), { zangar_passkey: "1" })));
  check((await cdp.send("WebAuthn.getCredentials", { authenticatorId })).credentials[0].signCount > assertions, "SSO cookie bypassed the passkey");
  log("SSO cookie does not bypass the passkey");

  // 4) ownership
  const passkeyId = list[0].id;
  if (!DEV) {
    const other = await nativeSignIn((await newUser()).phone);
    check(await remove(other, passkeyId) === 404, "another user deleted the passkey");
    check((await keys(other)).length === 0, "another user sees passkeys");
    log("foreign key: 404, not listed, not deleted");
  }
  check((await api("GET", "/zangar-passkeys/credentials", null)).status === 401, "anonymous list");
  check((await api("DELETE", `/zangar-passkeys/credentials/${passkeyId}`, null)).status === 401, "anonymous delete");
  check((await api("GET", "/zangar-passkeys/credentials", again.access_token + "x")).status === 401, "bad signature accepted");

  // 5) a stale session (a real wait; refreshing the token must not help)
  log(`waiting ${Math.round((signedInAt + STALE_MS - Date.now()) / 1000)} s for the sign-in to age`);
  await sleep(Math.max(0, signedInAt + STALE_MS - Date.now()));
  const stale = await refresh(again);
  check(stale.status === 200, "refresh " + stale.status);
  check(await remove(stale.body, passkeyId) === 409, "a stale session deleted the passkey");
  check((await api("POST", "/zangar-passkeys/handoff", stale.body.access_token, { code_challenge: pkce().c })).status === 409, "a stale session got a ticket");
  check((await keys(stale.body)).length === 1, "passkey gone after a refused delete");
  log("stale session: delete and handoff refused (409), token refresh does not help");

  // 6) re-authenticate with the passkey, then delete
  const p6 = pkce();
  const byKey = await exchange((await callbackOf(() => go(authUrl(p6, { zangar_passkey: "1", prompt: "login" })))).code, p6);
  check(await remove(byKey, passkeyId) === 204 && (await keys(byKey)).length === 0, "delete after passkey re-authentication");
  log("deleted after re-authentication with the passkey");
  await ctx.clearCookies();
  await stopsAt(authUrl(pkce(), { zangar_passkey: "1" }), "#kc-try-again, #phone", "a deleted passkey still signed in");
  await sleep(3000);
  await shot("2-removed-key");
  log("deleted passkey refused");

  // 7) re-authenticate with SMS, then delete (e.g. the lost phone's key)
  await cdp.send("WebAuthn.removeVirtualAuthenticator", { authenticatorId });
  ({ authenticatorId } = await cdp.send("WebAuthn.addVirtualAuthenticator", { options: device }));
  await register(byKey);
  const second = (await keys(byKey))[0].id;
  await ctx.clearCookies();
  const p7 = pkce();
  await go(authUrl(p7, { prompt: "login" }));
  const bySms = await phoneSignIn(user.phone, p7);
  check(claims(bySms.access_token).sub === sub, "SMS sign-in reached another account");
  check(await remove(bySms, second) === 204, "delete after SMS re-authentication");
  log("deleted after re-authentication with SMS; ordinary SMS sign-in works");

  if (!DEV) {
    // 8) a ticket bypasses neither required actions, nor the role gate, nor another account's browser session
    const pending = await newUser();
    const pt = await nativeSignIn(pending.phone);
    const p8 = pkce();
    const t8 = await ticketFor(pt, p8);
    await admin("PUT", `/admin/realms/${REALM}/users/${pending.id}`, { requiredActions: ["CONFIGURE_TOTP"] });
    await ctx.clearCookies();
    await stopsAt(registration(p8, t8), "#totp, #kc-totp-settings-form", "a ticket skipped a required action");
    log("pending required action is enforced before anything else");

    const partner = await newUser("zangar-business");
    const bt = await nativeSignIn(partner.phone, "zangar-business");
    const p9 = pkce();
    const t9 = await ticketFor(bt, p9);
    await ctx.clearCookies();
    await stopsAt(registration(p9, t9, "zangar-pro"), "#phone", "a ticket crossed to another client");
    await ctx.clearCookies();
    const p10 = pkce();
    const t10 = await ticketFor(bt, p10);
    await admin("DELETE", `/admin/realms/${REALM}/users/${partner.id}/role-mappings/realm`, [partner.role]);
    await stopsAt(registration(p10, t10, "zangar-business"), "#kc-error-message, .alert-error", "a ticket passed the role gate after the role was removed");
    check(!(await page.$("#registerWebAuthn")), "registration offered without the role");
    log("role gate and client binding hold");

    const a = await newUser(), b = await newUser();
    const at = await nativeSignIn(a.phone);
    await ctx.clearCookies();
    const pb = pkce();
    await go(authUrl(pb, {}));
    const bt2 = await phoneSignIn(b.phone, pb);
    const p11 = pkce();
    await stopsAt(registration(p11, await ticketFor(at, p11)), "#kc-error-message", "a ticket registered over another user's session");
    check(!(await page.$("#registerWebAuthn")), "registration offered in another user's browser");
    check((await keys(bt2)).length === 0 && (await keys(at)).length === 0, "a passkey appeared");
    await cdp.send("WebAuthn.removeVirtualAuthenticator", { authenticatorId });
    ({ authenticatorId } = await cdp.send("WebAuthn.addVirtualAuthenticator", { options: device }));
    check((await refresh(bt2)).status === 200, "the other user's session was ended");
    await register(at, null, { keepCookies: true });   // the browser forgot the other account
    log("another user's browser session: refused, left untouched; the next attempt works");

    // the same user's real browser session is used as it is: not marked, not ended
    await ctx.clearCookies();
    const c = await newUser();
    const pc = pkce();
    await go(authUrl(pc, {}));
    const own = await phoneSignIn(c.phone, pc);   // an app that signed in through the browser: its session is the cookie's
    await cdp.send("WebAuthn.removeVirtualAuthenticator", { authenticatorId });
    ({ authenticatorId } = await cdp.send("WebAuthn.addVirtualAuthenticator", { options: device }));
    const p12 = pkce();
    await go(registration(p12, await ticketFor(own, p12)));
    await page.waitForSelector("#registerWebAuthn", { timeout: 15000 });
    const done = await callbackOf(() => page.click("#registerWebAuthn"));
    const kept = await exchange(done.code, p12);
    check(claims(kept.access_token).sid === claims(own.access_token).sid && !claims(kept.access_token).zangar_handoff && claims(kept.access_token).roles, "the real session was altered");
    log("same user's real session: registration works, session keeps its roles");

  }

  await browser.close();
  console.log("PASSKEY APP E2E OK");
})().catch((e) => { console.error("PASSKEY APP E2E FAILED:", String(e.message).replace(/\b\d{6}\b/g, "******")); process.exit(1); });   // Playwright call logs quote filled values

// Passkey pages inside the app's system browser. Verification stays entirely Keycloak's: this only removes two needless taps.
// 1. Keycloak's registration script asks for the key's name with window.prompt: answer with the device's own name instead.
// 2. When the app asked for its passkey (data-zg-auto), press Keycloak's button once. iOS is left alone: WebKit wants a tap.
(() => {
  const ios = /iPhone|iPad|iPod/.test(navigator.userAgent);
  const platform = /iPad/.test(navigator.userAgent) ? "iPad" : ios ? "iPhone"
    : /Android/.test(navigator.userAgent) ? "Android" : "Passkey";
  let device = platform;
  if (navigator.userAgentData && navigator.userAgentData.getHighEntropyValues) {
    navigator.userAgentData.getHighEntropyValues(["model"])
      .then((v) => { if (v.model) device = v.model; })
      .catch(() => {});
  }
  window.addEventListener("load", () => {
    if (document.getElementById("registerWebAuthn")) window.prompt = () => device.slice(0, 64);
    if (document.body.dataset.zgAuto === "passkey" && !ios) document.getElementById("authenticateWebAuthnButton")?.click();
  });
})();

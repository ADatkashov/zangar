// Resend countdown. The server enforces the cooldown; this only mirrors it so the button is not clicked in vain.
document.addEventListener("DOMContentLoaded", () => {
  const btn = document.getElementById("resend");
  if (!btn) return;
  let left = parseInt(btn.dataset.cooldown || "0", 10);
  if (!left) return;
  const label = btn.textContent.trim();
  const live = document.getElementById("resend-timer");
  btn.disabled = true;
  const tick = () => {
    if (left <= 0) { btn.disabled = false; btn.textContent = label; if (live) live.textContent = ""; return; }
    if (live) live.textContent = String(left);
    btn.textContent = label + " (" + left + ")";
    left -= 1;
    setTimeout(tick, 1000);
  };
  tick();
});

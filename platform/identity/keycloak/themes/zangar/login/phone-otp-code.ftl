<#import "template.ftl" as layout>
<@layout.registrationLayout displayMessage=true; section>
  <#if section = "header">${msg("otpCodeTitle")}
  <#elseif section = "form">
    <p class="zg-lead">${msg("otpCodeSentTo", phoneMasked)}</p>
    <form id="zangar-code-form" class="zg-form" action="${url.loginAction}" method="post" novalidate>
      <div class="zg-field">
        <label for="code">${msg("otpCodeLabel")}</label>
        <input id="code" name="code" class="zg-code" type="text" inputmode="numeric" autocomplete="one-time-code" pattern="[0-9]*" maxlength="${codeLength?c}" autofocus required />
      </div>
      <button type="submit" class="zg-btn zg-btn-primary">${msg("otpVerify")}</button>
    </form>
    <form id="zangar-resend-form" class="zg-row" action="${url.loginAction}" method="post">
      <button type="submit" name="resend" value="1" id="resend" data-cooldown="${resendSeconds?c}" class="zg-link">${msg("otpResend")}</button>
      <span id="resend-timer" class="zg-sr" aria-live="polite"></span>
      <button type="submit" name="change" value="1" id="change" class="zg-link">${msg("otpChangeNumber")}</button>
    </form>
  </#if>
</@layout.registrationLayout>

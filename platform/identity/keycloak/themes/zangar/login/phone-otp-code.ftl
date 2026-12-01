<#import "template.ftl" as layout>
<@layout.registrationLayout displayMessage=true; section>
  <#if section = "header">${msg("otpCodeTitle")}
  <#elseif section = "form">
    <form id="zangar-code-form" class="zangar-otp" action="${url.loginAction}" method="post" novalidate>
      <p>${msg("otpCodeSentTo", phoneMasked)}</p>
      <label for="code">${msg("otpCodeLabel")}</label>
      <input id="code" name="code" type="text" inputmode="numeric" autocomplete="one-time-code" pattern="[0-9]*" maxlength="${codeLength}" autofocus required />
      <button type="submit" class="pf-v5-c-button pf-m-primary">${msg("otpVerify")}</button>
    </form>
    <form id="zangar-resend-form" action="${url.loginAction}" method="post">
      <button type="submit" name="resend" value="1" id="resend" data-cooldown="${resendSeconds}" class="pf-v5-c-button pf-m-link">${msg("otpResend")}</button>
      <button type="submit" name="change" value="1" id="change" class="pf-v5-c-button pf-m-link">${msg("otpChangeNumber")}</button>
    </form>
  </#if>
</@layout.registrationLayout>

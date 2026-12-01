<#import "template.ftl" as layout>
<@layout.registrationLayout displayMessage=true; section>
  <#if section = "header">${msg("otpPhoneTitle")}
  <#elseif section = "form">
    <form id="zangar-phone-form" class="zangar-otp" action="${url.loginAction}" method="post" novalidate>
      <label for="phone">${msg("otpPhoneLabel")}</label>
      <input id="phone" name="phone" type="tel" inputmode="tel" autocomplete="tel" autofocus required aria-describedby="phone-help" />
      <p id="phone-help">${msg("otpPhoneHelp")}</p>
      <button type="submit" class="pf-v5-c-button pf-m-primary">${msg("otpSendCode")}</button>
    </form>
  </#if>
</@layout.registrationLayout>

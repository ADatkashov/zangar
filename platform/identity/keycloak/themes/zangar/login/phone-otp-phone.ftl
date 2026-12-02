<#import "template.ftl" as layout>
<@layout.registrationLayout displayMessage=true; section>
  <#if section = "header">${msg("otpPhoneTitle")}
  <#elseif section = "form">
    <form id="zangar-phone-form" class="zg-form" action="${url.loginAction}" method="post" novalidate>
      <div class="zg-field">
        <label for="phone">${msg("otpPhoneLabel")}</label>
        <input id="phone" name="phone" type="tel" inputmode="tel" autocomplete="tel" autofocus required placeholder="+7 701 123 45 67" aria-describedby="phone-help" />
        <p id="phone-help" class="zg-help">${msg("otpPhoneHelp")}</p>
      </div>
      <button type="submit" class="zg-btn zg-btn-primary">${msg("otpSendCode")}</button>
    </form>
    <#-- Passkey (WebAuthn) is a second ALTERNATIVE in the flow: Keycloak offers it through its standard "try another way" selector. -->
    <#if auth?? && auth.showTryAnotherWayLink()>
      <form id="kc-select-try-another-way-form" class="zg-form zg-alt" action="${url.loginAction}" method="post">
        <input type="hidden" name="tryAnotherWay" value="on" />
        <button type="submit" id="try-another-way" class="zg-btn zg-btn-secondary">${msg("doTryAnotherWay")}</button>
      </form>
    </#if>
  </#if>
</@layout.registrationLayout>

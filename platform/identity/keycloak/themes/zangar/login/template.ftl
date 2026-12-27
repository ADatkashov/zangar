<#macro registrationLayout bodyClass="" displayInfo=false displayMessage=true displayRequiredFields=false>
<!DOCTYPE html>
<html class="${properties.kcHtmlClass!}" lang="${lang}"<#if realm.internationalizationEnabled> dir="${(locale.rtl)?then('rtl','ltr')}"</#if>>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
  <meta name="color-scheme" content="light dark">
  <meta name="robots" content="noindex, nofollow">
  <title>${msg("zgBrand")} — <#nested "header">
  </title>
  <link rel="icon" href="${url.resourcesPath}/img/favicon.svg" type="image/svg+xml">
  <#if properties.styles?has_content>
    <#list properties.styles?split(' ') as style>
      <link href="${url.resourcesPath}/${style}" rel="stylesheet" />
    </#list>
  </#if>
  <#if properties.scripts?has_content>
    <#list properties.scripts?split(' ') as script>
      <script src="${url.resourcesPath}/${script}" defer></script>
    </#list>
  </#if>
  <#if scripts??>
    <#list scripts as script>
      <script src="${script}" defer></script>
    </#list>
  </#if>
  <#-- Bare module specifiers used by Keycloak's WebAuthn scripts (webauthnRegister.js imports "rfc4648"). -->
  <script type="importmap">
    { "imports": { "rfc4648": "${url.resourcesCommonPath}/vendor/rfc4648/rfc4648.js" } }
  </script>
  <script type="module">
    import { startSessionPolling } from "${url.resourcesPath}/js/authChecker.js";
    startSessionPolling("${url.ssoLoginInOtherTabsUrl?no_esc}");
  </script>
  <#if authenticationSession??>
  <script type="module">
    import { checkAuthSession } from "${url.resourcesPath}/js/authChecker.js";
    checkAuthSession("${authenticationSession.authSessionIdHash}");
  </script>
  </#if>
</head>
<body class="${properties.kcBodyClass!}" data-page-id="login-${pageId}"<#if zangarAutoPasskey??> data-zg-auto="passkey"</#if>>
  <a class="zg-skip" href="#zg-main">${msg("zgSkip")}</a>
  <div class="zg-shell">
    <header class="zg-top">
      <span class="zg-brand" aria-label="${msg("zgBrand")}"><svg width="28" height="28" viewBox="0 0 32 32" aria-hidden="true"><rect width="32" height="32" rx="9" fill="currentColor"/><path d="M9 10h14l-9 12h9" fill="none" stroke="var(--zg-on-accent)" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></svg><span>ZANGAR</span></span>
      <#if realm.internationalizationEnabled && locale.supported?size gt 1>
      <nav class="zg-locales" aria-label="${msg("languages")}">
        <#list locale.supported as l>
          <a href="${l.url}" lang="${l.languageTag}" <#if l.languageTag == locale.currentLanguageTag>aria-current="true"</#if>>${l.languageTag?upper_case}</a>
        </#list>
      </nav>
      </#if>
    </header>
    <main id="zg-main" class="zg-card" tabindex="-1">
      <h1 class="zg-title"><#nested "header"></h1>
      <#if displayMessage && message?has_content && (message.type != 'warning' || !isAppInitiatedAction??)>
        <div class="zg-alert zg-alert-${message.type}" role="<#if message.type = 'error'>alert<#else>status</#if>" aria-live="polite">
          <span>${kcSanitize(message.summary)?no_esc}</span>
        </div>
      </#if>
      <#nested "form">
      <#if auth?has_content && auth.showTryAnotherWayLink()>
        <form id="kc-select-try-another-way-form" action="${url.loginAction}" method="post" class="zg-secondary">
          <input type="hidden" name="tryAnotherWay" value="on"/>
          <button type="submit" class="zg-link">${msg("doTryAnotherWay")}</button>
        </form>
      </#if>
      <#nested "info">
    </main>
    <footer class="zg-foot"><span>${msg("zgFooter")}</span></footer>
  </div>
</body>
</html>
</#macro>

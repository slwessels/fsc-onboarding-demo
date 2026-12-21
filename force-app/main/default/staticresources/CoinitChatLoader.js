// CoinIT chat loader. Loaded by the site's head markup (inline scripts are blocked by the site's security policy).
// The footer component says which chat to start: onboarding when signed out, investment when signed in.
(function () {
  var chats = {
    onboarding: { deployment: 'CoinIT_Onboarding_Chat', site: 'ESWCoinITOnboard1796911089745' },
    investment: { deployment: 'CoinIT_Investment_Chat', site: 'ESWCoinITInvestm1796911261431' }
  };
  var started = false;
  document.addEventListener('coinit-chat-start', function (e) {
    var chat = chats[e.detail];
    if (started || !chat) { return; }
    started = true;
    var base = 'https://test9.my.site.com/' + chat.site;
    var s = document.createElement('script');
    s.src = base + '/assets/js/bootstrap.min.js';
    s.onload = function () {
      try {
        window.embeddedservice_bootstrap.settings.language = 'en_US';
        window.embeddedservice_bootstrap.init('00DjX000000pSzy', chat.deployment, base, { scrt2URL: 'https://test9.my.salesforce-scrt.com' });
      } catch (err) { console.error('CoinIT chat could not start', err); }
    };
    document.head.appendChild(s);
  });
})();

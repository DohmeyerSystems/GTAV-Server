/* YouTool UI strings.
   Every text the player sees comes from localization/<lang>.lua: the client sends
   the whole table as { action: 'i18n', strings } before it opens a UI (tablet,
   manager, phone app). This file must load BEFORE the page's own scripts so its
   message listener runs first and the strings are in place when 'open' arrives.

     t('cart_add')                 -> 'Add to cart'
     t('vault_short', 10, 20)      -> fills %s / %d in order, %% is a literal %
     <span data-i18n="cart_title"></span>               textContent
     <input data-i18n-placeholder="search_placeholder">  placeholder
     <button data-i18n-title="close_tip">                title tooltip
     escapeHtml(value)             -> for any text put into innerHTML            */

window.YT_L = window.YT_L || {};

// A missing key returns the key itself (visible, never throws).
window.t = function (key) {
  const s = window.YT_L[key];
  if (typeof s !== 'string') return key;
  let i = 0;
  const args = arguments;
  return s.replace(/%([sd%])/g, function (m, c) {
    if (c === '%') return '%';
    i++; return i < args.length ? String(args[i]) : '';
  });
};

window.escapeHtml = function (s) {
  if (s == null) return '';
  return String(s).replace(/[&<>"']/g, function (c) {
    return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
  });
};

window.applyI18n = function (root) {
  const r = root || document;
  r.querySelectorAll('[data-i18n]').forEach(function (el) { el.textContent = t(el.dataset.i18n); });
  r.querySelectorAll('[data-i18n-placeholder]').forEach(function (el) { el.placeholder = t(el.dataset.i18nPlaceholder); });
  r.querySelectorAll('[data-i18n-title]').forEach(function (el) { el.title = t(el.dataset.i18nTitle); });
};

window.addEventListener('message', function (event) {
  const d = event.data;
  if (!d || d.action !== 'i18n' || typeof d.strings !== 'object') return;
  window.YT_L = d.strings || {};
  window.applyI18n();
});

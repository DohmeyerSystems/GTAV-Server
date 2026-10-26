// Surface uncaught NUI errors as a toast so they're visible without devtools.
window.addEventListener('error', function (ev) {
  try {
    var t = document.getElementById('toast');
    var m = document.getElementById('toast-message');
    if (t && m) {
      m.textContent = 'UI error: ' + (ev.message || 'unknown') + ' @' + (ev.lineno || '?');
      t.style.background = '#b8473b';
      t.classList.remove('hidden');
      setTimeout(function () { t.classList.add('hidden'); }, 6000);
    }
  } catch (_) {}
});

// State
let catalog = null;
let cart = [];
let currentCategory = 'all';
let currentSubcategory = 'all';
let searchQuery = '';
let priceMode = 'max';
let priceValue = 0;
let selectedItem = null;
let cartPanelVisible = true;
let setsDefs = {}; // Furniture set definitions { [setId]: {setId, name, discount, items:[{catalogItemId, quantity}]} }
const expandedCartSets = new Set(); // setIds whose cart entry is expanded — survives renderCart()
let detailPreQty = 1; // pre-add quantity selector for the open item detail (used until item is in cart)
let lastFocusOpenAt = 0; // timestamp of a programmatic focus-open (View in Tablet); the
                         // in-world select click bleeds into the focused NUI and would
                         // immediately close the just-opened panel — guard against it.

// Sort state (cycled by #sort-btn)
let sortMode = 0;
const SORT_MODES = [ // label = localization key, resolved with t() when shown
  { label: 'shop_sort_name_az',    icon: 'fa-arrow-down-a-z',        cmp: (a, b) => itemSortName(a).localeCompare(itemSortName(b)) },
  { label: 'shop_sort_name_za',    icon: 'fa-arrow-up-a-z',          cmp: (a, b) => itemSortName(b).localeCompare(itemSortName(a)) },
  { label: 'shop_sort_price_asc',  icon: 'fa-arrow-down-short-wide', cmp: (a, b) => (Number(a.price) || 0) - (Number(b.price) || 0) },
  { label: 'shop_sort_price_desc', icon: 'fa-arrow-up-wide-short',   cmp: (a, b) => (Number(b.price) || 0) - (Number(a.price) || 0) },
];
function itemSortName(item) {
  return String(item.name || item.model || item.id || '').toLowerCase();
}

// Currency (set from server config on open)
let currSymbol = '$';
let currPos = 'before';
function fmtPrice(p) {
  const num = Number(p || 0).toLocaleString('en-US');
  if (!p && p !== 0) return t('shop_free');
  return currPos === 'after' ? num + currSymbol : currSymbol + num;
}

// ============================================
// SOUND SYSTEM (off by default; Config.Sounds.ui = 'native' for GTA frontend sounds)
// ============================================
var soundsEnabled = false;
function playSound(soundName) {
  if (!soundsEnabled) return;
  fetch('https://prompt_youtool_store_system/playSound', {
    method: 'POST',
    body: JSON.stringify({ sound: soundName })
  }).catch(function() {});
}

// DOM Elements
const app = document.getElementById('app');
const categoriesList = document.getElementById('categories-list');
const productsGrid = document.getElementById('products-grid');
const cartCount = document.getElementById('cart-count');
const cartItems = document.getElementById('cart-items');
const cartTotalPrice = document.getElementById('cart-total-price');
const searchInput = document.getElementById('search-input');
const searchClear = document.getElementById('search-clear');
const subcategoryFilterBtn = document.getElementById('subcategory-filter-btn');
const priceFilterBtn = document.getElementById('price-filter-btn');
const subcategoryPopover = document.getElementById('subcategory-popover');
const pricePopover = document.getElementById('price-popover');
const subcategoryList = document.getElementById('subcategory-list');
const subcategoryFilterLabel = document.getElementById('subcategory-filter-label');
const priceFilterLabel = document.getElementById('price-filter-label');
const priceRange = document.getElementById('price-range');
const priceRangeValue = document.getElementById('price-range-value');
const priceModeMax = document.getElementById('price-mode-max');
const priceModeMin = document.getElementById('price-mode-min');
const clearFiltersBtn = document.getElementById('clear-filters');
const itemDetail = document.getElementById('item-detail');
const cartPanel = document.getElementById('cart-panel');
const checkoutModal = document.getElementById('checkout-modal');
const toast = document.getElementById('toast');
const toastMessage = document.getElementById('toast-message');
const uiBody = document.querySelector('.ui-body');
const processingOverlay = document.getElementById('processing-overlay');
let processingWatchdog = null;

function showProcessing() {
  if (!processingOverlay) return;
  processingOverlay.classList.remove('hidden');
  // Safety net: a large order is paced ~250ms/item server-side; even ~99 items
  // resolves well under 30s. If no result arrives by then, something went wrong
  // server-side — drop the overlay so the UI never hangs.
  if (processingWatchdog) clearTimeout(processingWatchdog);
  processingWatchdog = setTimeout(hideProcessing, 30000);
}
function hideProcessing() {
  if (processingOverlay) processingOverlay.classList.add('hidden');
  if (processingWatchdog) { clearTimeout(processingWatchdog); processingWatchdog = null; }
}

let stockPools = null;        // { [class]: points } for current store, or null in Passive
let stockClassPoints = null;  // { [class]: pointsPerUnit }
let economyMode = 'Passive';

// How many whole units of an item the store can sell. Infinite unless Active.
function unitsInStock(item) {
  if (economyMode !== 'Active' || !stockPools || !stockClassPoints) return Infinity;
  const cost = stockClassPoints[item.stockClass];
  if (!cost || cost <= 0) return Infinity;      // unknown class never blocks
  const pts = stockPools[item.stockClass] || 0;
  return Math.floor(pts / cost);
}

// In-store "[E] Open Tablet" prompt (Config.Tablet.prompt = 'nui')
function setPrompt(show, key, label) {
  const wrap = document.getElementById('yt-prompt');
  if (!wrap) return;
  if (key) document.getElementById('yt-prompt-key').textContent = key;
  if (label) document.getElementById('yt-prompt-label').textContent = label;
  wrap.classList.toggle('is-visible', show);
}

// NUI Message Handler
window.addEventListener('message', function(event) {
  const data = event.data;
  
  switch (data.action) {
    case 'open':
      if (data.catalog) catalog = data.catalog;   // omitted when the copy we hold is current
      cart = data.cart || [];
      soundsEnabled = !!data.soundsEnabled;
      economyMode = data.economyMode || 'Passive';
      stockPools = data.stock || null;
      stockClassPoints = data.classPoints || null;
      window.YT_ECONOMY_MODE = economyMode;
      // Manager header pill for the Stock tool: right from the first open, not only once Stock is clicked.
      const stockPill = document.getElementById('stock-mode-pill');
      if (stockPill) { stockPill.textContent = t(economyMode === 'Active' ? 'mgr_on' : 'mgr_off'); stockPill.classList.toggle('off', economyMode !== 'Active'); }
      window.YT_STOCK_POOLS = stockPools;
      window.YT_STOCK_CLASS_POINTS = stockClassPoints;
      window.YT_STOCK_MAX = data.classMax || null;
      window.YT_STORE = data.store || null;
      window.YT_PALLET_POINTS = data.palletPoints || 100;
      window.YT_STOCK_LOW_PCT = Number(data.stockLowPercent) || 20;
      window.YT_MARKUP = data.markup || { global: 0, categories: {} };
      window.YT_ALLOW_NEGATIVE = !!data.allowNegative;
      window.YT_MARKUP_MAX = data.markupMax || 0;   // 0 = no server cap
      window.YT_PERMS = data.perms || {};           // Phase 5b permission map
      // Per-permission tool visibility (e.g. hide the Staff tab without staff.view).
      try {
        document.querySelectorAll('.tool[data-perm]').forEach(function (t) {
          t.classList.toggle('hidden', !window.YT_PERMS[t.dataset.perm]);
        });
      } catch (_) {}
      if (data.currency) {
        currSymbol = data.currency.symbol || '$';
        currPos = data.currency.position || 'before';
      }
      const currEl = document.querySelector('.filter-currency');
      if (currEl) currEl.textContent = currSymbol;
      // Expose catalog to the manager module so it can render product list
      window.CATALOG_DATA = catalog;
      // Expose current store for manager entity-set toggles
      window.CURRENT_STORE = data.store || null;
      // Update manager header with current store name
      const storeNameEl = document.getElementById('mgr-store-name');
      if (storeNameEl && data.store && data.store.name) {
        storeNameEl.textContent = data.store.name.replace(/^YouTool Furniture Store\s*[-–—]\s*/, '');
      }
      // Toggle Manager button visibility
      try {
        const mgrBtn = document.getElementById('manager-open-btn');
        if (mgrBtn) mgrBtn.classList.toggle('hidden', !data.isManager);
      } catch (_) {}
      openUI();
      // Refresh furniture set definitions — sidebar "Furniture Sets" entry appears when any exist
      fetch('https://prompt_youtool_store_system/getSetDefinitions', {
        method: 'POST',
        body: JSON.stringify({})
      })
      .then(r => r.json())
      .then(res => {
        setsDefs = (res && res.definitions) || {};
        renderCategories();
      })
      .catch(() => {});
      // If a specific item was requested, show its detail
      if (data.focusItemId) {
        setTimeout(() => {
          showItemDetail(data.focusItemId);
          lastFocusOpenAt = Date.now();   // absorb the stray select-click below
        }, 100);
      }
      // If opened via manager target, jump straight into manager mode + catalog item
      if (data.openManagerWithItem) {
        setTimeout(() => {
          window.dispatchEvent(new CustomEvent('youtool-manager-open-item', { detail: data.openManagerWithItem }));
          const tc = document.getElementById('tablet-content');
          if (tc) tc.classList.add('manager-mode');
          window.dispatchEvent(new CustomEvent('youtool-manager-open'));
        }, 50);
      }
      // If opened via the "View Set" target, jump straight into the set overlay
      if (data.openSetDetail && data.openSetDetail.setId) {
        setTimeout(() => {
          showSetDetail(data.openSetDetail.setId, data.openSetDetail.instanceId);
        }, 100);
      }
      break;
      
    case 'close':
      hideProcessing();
      closeUI();
      break;

    case 'prompt':
      setPrompt(!!data.show, data.key, data.label);
      break;

    case 'stockChanged':
      stockPools = data.stock || stockPools;
      window.YT_STOCK_POOLS = stockPools;
      renderProducts();
      if (typeof window.ytStockRefresh === 'function') window.ytStockRefresh();
      break;

    case 'vaultChanged':
      window.YT_VAULT_BALANCE = data.balance;
      // Freight cart pulls the fresh balance on refresh.
      if (typeof window.ytStockRefresh === 'function') window.ytStockRefresh();
      if (typeof window.ytVaultRefresh === 'function') window.ytVaultRefresh();
      break;

    case 'shipmentChanged':
      // Stock tab strip re-pulls the shipment on refresh.
      if (typeof window.ytStockRefresh === 'function') window.ytStockRefresh();
      break;

    case 'markupChanged':
      if (data.markup) window.YT_MARKUP = data.markup;
      if (typeof window.ytMarkupRefresh === 'function') window.ytMarkupRefresh();
      if (typeof window.ytCatalogRefresh === 'function') window.ytCatalogRefresh();
      break;

    case 'rolesChanged':
      if (typeof window.ytStaffRefresh === 'function') window.ytStaffRefresh();
      break;
      
    case 'catalogUpdated':
      catalog = data.catalog;
      window.CATALOG_DATA = catalog;
      if (typeof window.ytCatalogRefresh === 'function') window.ytCatalogRefresh();
      renderProducts();
      renderCart();
      if (selectedItem) {
        const fresh = catalog.items.find(i => i.id === selectedItem.id);
        if (fresh) showItemDetail(fresh.id);
      }
      break;

    case 'youtool:refreshSets':
      // Set placement flow finished — tell the manager module to reload sets
      window.dispatchEvent(new CustomEvent('youtool-sets-refresh'));
      break;

    case 'updateCart':
      cart = data.cart || [];
      renderCart();
      break;
      
    case 'focusItem':
      focusItem(data.itemId);
      break;
      
    case 'openCheckout':
      openCheckoutModal();
      break;
      
    case 'checkoutSuccess':
      hideProcessing();
      cart = [];
      renderCart();
      closeCheckoutModal();
      closeHouseSelectModal();
      playSound('success');
      showToast(data.message || t('shop_purchase_complete'));
      break;

    case 'checkoutFailed':
      hideProcessing();
      playSound('error');
      showToast(data.message || t('shop_checkout_failed'), true);
      break;

    case 'selectHouse':
      hideProcessing();
      closeCheckoutModal();
      showHouseSelectModal(data.houses, data.total);
      break;

    case 'checkoutCancelled':
      hideProcessing();
      closeHouseSelectModal();
      showToast(data.message || t('shop_purchase_cancelled'), true);
      break;

    case 'viewSet':
      showSetDetail(data.setId, data.instanceId);
      break;

    case 'previewEnter':
      // Hide the catalog and show the AR preview HUD (the client owns focus/controls now)
      app.classList.add('hidden');
      showPreviewHud(data.name);
      break;

    case 'previewExit':
      hidePreviewHud();
      app.classList.remove('hidden');
      break;
  }
});

// AR preview HUD (letterbox + vignette + prop name + control hints)
function showPreviewHud(name) {
  const hud = document.getElementById('preview-hud');
  if (!hud) return;
  const nameEl = document.getElementById('preview-hud-name');
  if (nameEl) nameEl.textContent = name || '';
  hud.classList.remove('hidden');
}
function hidePreviewHud() {
  const hud = document.getElementById('preview-hud');
  if (hud) hud.classList.add('hidden');
}

// Keyboard Handler
document.addEventListener('keydown', function(event) {
  if (event.key === 'Escape') {
    var ccm = document.getElementById('confirm-clear-modal');
    if (ccm && !ccm.classList.contains('hidden')) {
      ccm.classList.add('hidden');
      return;
    }
    var hsm = document.getElementById('house-select-modal');
    if (hsm && !hsm.classList.contains('hidden')) {
      cancelHouseSelect();
    } else if (!checkoutModal.classList.contains('hidden')) {
      closeCheckoutModal();
    } else if (!app.classList.contains('hidden')) {
      closeUI();
      fetch('https://prompt_youtool_store_system/close', {
        method: 'POST',
        body: JSON.stringify({})
      }).catch(() => {});
    }
  }
});

// Open UI
function openUI() {
  app.classList.remove('hidden');
  currentCategory = 'all';
  currentSubcategory = 'all';
  searchQuery = '';
  priceMode = 'max';
  priceValue = 0;
  searchInput.value = '';
  if (searchClear) searchClear.classList.add('hidden');
  hideFilterPopovers();
  updateSubcategoryLabel();
  updatePriceLabel();
  if (priceRange) {
    initPriceRange();
  } else {
    if (priceRangeValue) priceRangeValue.textContent = Number(priceValue || 0).toLocaleString('en-US');
    updatePriceModeButtons();
  }
  renderCategories();
  renderSubcategories();
  initPriceRange();
  // Same catalog, stock and filters as the grid already shows: keep its cards.
  if (catalog !== gridCatalog || productsKey() !== gridKey) renderProducts();
  else fillProductGrid();
  renderCart();
  // Start with cart panel hidden (overlay style)
  hideCartPanel();
}

// Close UI
function closeUI() {
  app.classList.add('hidden');
  selectedItem = null;
}

// Render Categories
function renderCategories() {
  if (!catalog || !catalog.items) return;
  
  // Extract unique categories (now using 'category' field instead of 'categoryId')
  const categories = new Set();
  catalog.items.forEach(item => {
    if (item.category) {
      categories.add(item.category);
    }
  });
  
  let html = `<div class="category-item ${currentCategory === 'all' ? 'active' : ''}" data-category="all">
    <i class="fas fa-th-large mr-2"></i>${escapeHtml(t('shop_all_items'))}
  </div>`;
  
  // Sort categories alphabetically
  const sortedCategories = Array.from(categories).sort((a, b) => a.localeCompare(b));
  
  sortedCategories.forEach(cat => {
    const icon = getCategoryIcon(cat);
    html += `<div class="category-item ${currentCategory === cat ? 'active' : ''}" data-category="${escapeHtml(cat)}">
      <i class="${icon} mr-2"></i>${escapeHtml(cat)}
    </div>`;
  });

  // Furniture Sets entry (green identity) — only when set definitions exist.
  // Uses data-category like normal entries so the shared click handler below just works.
  const setsCount = Object.keys(setsDefs).length;
  if (setsCount > 0) {
    html += `<div class="categories-divider"></div>
    <div class="category-item sets-entry ${currentCategory === '__sets' ? 'active' : ''}" data-category="__sets">
      <i class="fas fa-layer-group mr-2"></i>${escapeHtml(t('shop_furniture_sets'))}
      <span class="sets-entry-count">${setsCount}</span>
    </div>`;
  }

  categoriesList.innerHTML = html;
  
  // Add click handlers
  categoriesList.querySelectorAll('.category-item').forEach(el => {
    el.addEventListener('click', function() {
      playSound('click');
      currentCategory = this.dataset.category;
      currentSubcategory = 'all';
      renderCategories();
      renderSubcategories();
      renderProducts();
    });
  });
}

// Get category icon — matches exact catalog category names
function getCategoryIcon(category) {
  if (!category) return 'fas fa-store';

  const icons = {
    'Bar & Entertainment':    'fas fa-champagne-glasses',
    'Bathroom & Laundry':     'fas fa-shower',
    'Bedroom':                'fas fa-bed',
    'Building & Doors':       'fas fa-door-open',
    'Commercial & Specialty': 'fas fa-store',
    'Decor & Accessories':    'fas fa-palette',
    'Dining Room':            'fas fa-wine-glass-empty',
    'Electronics':            'fas fa-tv',
    'Garage & Workshop':      'fas fa-screwdriver-wrench',
    'Kitchen':                'fas fa-utensils',
    'Lighting':               'fas fa-lightbulb',
    'Living Room':            'fas fa-couch',
    'Miscellaneous':          'fas fa-boxes-stacked',
    'Office':                 'fas fa-briefcase',
    'Outdoor & Patio':        'fas fa-tree',
    'Storage':                'fas fa-box-archive',
  };

  return icons[category] || 'fas fa-tag';
}

// Render Subcategories
function renderSubcategories() {
  if (!catalog || !catalog.items || !subcategoryList) return;

  const subcategories = new Set();
  catalog.items.forEach(item => {
    if (currentCategory !== 'all' && item.category !== currentCategory) return;
    if (item.subcategory) subcategories.add(item.subcategory);
  });

  const items = ['all', ...Array.from(subcategories).sort((a, b) => a.localeCompare(b))];
  const rows = items.map(sub => {
    const label = sub === 'all' ? t('shop_all_subcategories') : sub;
    const active = sub === currentSubcategory ? 'active' : '';
    return `<button class="filter-list-item ${active}" data-subcategory="${escapeHtml(sub)}">${escapeHtml(label)}</button>`;
  });

  subcategoryList.innerHTML = rows.join('');
  updateSubcategoryLabel();

  subcategoryList.querySelectorAll('.filter-list-item').forEach(btn => {
    btn.addEventListener('click', function(event) {
      event.stopPropagation();
      playSound('click');
      currentSubcategory = this.dataset.subcategory || 'all';
      updateSubcategoryLabel();
      hideFilterPopovers();
      renderProducts();
      renderSubcategories();
    });
  });
}

// What the product grid was last rendered from (openUI skips an identical re-render).
let gridCatalog = null;
let gridKey = null;
function productsKey() {
  return JSON.stringify([currentCategory, currentSubcategory, searchQuery, priceMode, priceValue, sortMode,
    economyMode, stockPools, stockClassPoints, currSymbol, currPos]);
}

// The grid is built in batches: GRID_BATCH cards now, more as the player scrolls
// near the end, so opening or filtering never builds all 2,000+ cards at once.
const GRID_BATCH = 120;
let gridItems = [];   // filtered + sorted items the grid is showing
let gridShown = 0;    // how many of them have a card
let gridView = null;  // filters/sort those cards were built for

// Render Products
function renderProducts() {
  const resultCountEl = document.getElementById('result-count');
  gridCatalog = catalog;
  gridKey = productsKey();
  const prevView = gridView, prevShown = gridShown;
  gridItems = []; gridShown = 0; gridView = null;

  // Sets mode — hide subcategory/price/sort controls via class, render set cards instead
  const productsPanel = document.querySelector('.products-panel');
  if (productsPanel) productsPanel.classList.toggle('sets-mode', currentCategory === '__sets');
  if (currentCategory === '__sets') {
    renderSetsGrid(resultCountEl);
    return;
  }

  if (!catalog || !catalog.items) {
    productsGrid.innerHTML = '<div class="empty-state"><i class="fas fa-box-open"></i>' + escapeHtml(t('shop_no_products')) + '</div>';
    if (resultCountEl) resultCountEl.textContent = t('shop_count_items', 0);
    return;
  }
  
  let items = catalog.items;

  // Hide globally-delisted items from the customer grid (manager catalog keeps them).
  items = items.filter(item => !item.delisted);

  // Filter by category (now using 'category' instead of 'categoryId')
  if (currentCategory !== 'all') {
    items = items.filter(item => item.category === currentCategory);
  }

  // Filter by subcategory
  if (currentSubcategory !== 'all') {
    items = items.filter(item => item.subcategory === currentSubcategory);
  }
  
  // Filter by search
  if (searchQuery) {
    const query = searchQuery.toLowerCase();
    items = items.filter(item => {
      if (item.name && item.name.toLowerCase().includes(query)) return true;
      if (item.model && item.model.toLowerCase().includes(query)) return true;
      if (item.category && item.category.toLowerCase().includes(query)) return true;
      if (item.subcategory && item.subcategory.toLowerCase().includes(query)) return true;
      if (Array.isArray(item.aliases)) {
        return item.aliases.some(alias => alias && alias.toLowerCase().includes(query));
      }
      return false;
    });
  }

  // Filter by price (less/more)
  if (priceRange && priceRange.max !== '0' && priceValue !== Number(priceRange.max)) {
    const target = Number(priceValue || 0);
    items = items.filter(item => {
      const price = Number(item.price || 0);
      if (Number.isNaN(price)) return false;
      if (priceMode === 'min') return price >= target;
      return price <= target;
    });
  }
  
  // Result count (filtered)
  if (resultCountEl) {
    resultCountEl.textContent = items.length === 1 ? t('shop_count_item', items.length) : t('shop_count_items', items.length);
  }

  if (items.length === 0) {
    productsGrid.innerHTML = '<div class="empty-state"><i class="fas fa-search"></i>' + escapeHtml(t('shop_no_items_found')) + '</div>';
    return;
  }

  // Sort — copy first so the catalog order is never mutated
  items = items.slice().sort(SORT_MODES[sortMode].cmp);

  // A refresh of the same view (stock, prices) rebuilds as many cards as it had,
  // so the scroll position holds.
  gridView = JSON.stringify([currentCategory, currentSubcategory, searchQuery, priceMode, priceValue, sortMode]);
  gridItems = items;
  productsGrid.innerHTML = '';
  appendProductCards(Math.max(GRID_BATCH, gridView === prevView ? prevShown : 0));
  fillProductGrid();
}

// Add the next `count` cards of gridItems to the grid.
function appendProductCards(count) {
  const batch = gridItems.slice(gridShown, gridShown + count);
  if (batch.length === 0) return;

  let html = '';
  batch.forEach(item => {
    const price = fmtPrice(item.price);
    const imageSrc = item.image ? `../${item.image}` : '';
    const displayName = item.name || item.model || item.id;
    const subcategoryLabel = item.subcategory;
    const eyebrow = item.category || subcategoryLabel || '';
    const oos = unitsInStock(item) <= 0;
    const discounted = item.discountPct > 0 && item.wasPrice;
    const priceHtml = discounted
      ? `<span class="price-was">${fmtPrice(item.wasPrice)}</span><span class="price-now">${price}</span>`
      : price;

    html += `
      <div class="product-card${oos ? ' out-of-stock' : ''}" data-id="${escapeHtml(item.id)}">
        <div class="product-image-wrap">
          ${imageSrc ? `<img src="${escapeHtml(imageSrc)}" alt="${escapeHtml(displayName)}" class="product-image" onerror="this.src=''">` : '<div class="product-image"></div>'}
          <button class="card-preview" data-id="${escapeHtml(item.id)}" type="button" title="${escapeHtml(t('shop_preview_3d'))}"><i class="fas fa-cube"></i></button>
          ${oos ? '' : `<button class="card-add" data-id="${escapeHtml(item.id)}" type="button" title="${escapeHtml(t('shop_add_to_cart_tip'))}"><i class="fas fa-plus"></i></button>`}
          ${oos ? `<div class="oos-badge">${escapeHtml(t('shop_out_of_stock'))}</div>` : ''}
          ${(!oos && discounted) ? `<div class="discount-badge">-${escapeHtml(item.discountPct)}%</div>` : ''}
        </div>
        <div class="product-info">
          ${eyebrow ? `<div class="card-cat">${escapeHtml(eyebrow)}</div>` : ''}
          <div class="product-name" title="${escapeHtml(displayName)}">${escapeHtml(displayName)}</div>
          <div class="product-price">${priceHtml}</div>
        </div>
      </div>
    `;
  });

  productsGrid.insertAdjacentHTML('beforeend', html);
  const cards = Array.from(productsGrid.children).slice(gridShown);
  gridShown += batch.length;

  // Add click handlers
  cards.forEach(el => {
    el.addEventListener('click', function(event) {
      // Prevent the UI body click handler from closing the panel
      event.stopPropagation();
      playSound('click');
      flashAnimation(this, 'card-pressed');
      const itemId = this.dataset.id;
      showItemDetail(itemId);
    });
  });

  // Quick-add buttons (don't trigger the card's detail view)
  cards.forEach(card => card.querySelectorAll('.card-add').forEach(el => {
    el.addEventListener('click', function(event) {
      event.stopPropagation();
      playSound('click');
      quickAddConfirm(this);
      bumpCartBadge();
      addToCart(this.dataset.id, 1);
    });
  }));

  // Preview buttons (3D AR preview; don't trigger the card's detail view)
  cards.forEach(card => card.querySelectorAll('.card-preview').forEach(el => {
    el.addEventListener('click', function(event) {
      event.stopPropagation();
      playSound('click');
      const item = catalog.items.find(i => i.id === this.dataset.id);
      if (item) startPreview(item);
    });
  }));
}

// More cards while the end of the grid is within reach (also when a short batch
// can't scroll yet). Does nothing while the tablet is hidden.
function fillProductGrid() {
  const g = productsGrid;
  while (gridShown < gridItems.length && g.clientHeight > 0 &&
         g.scrollTop + g.clientHeight > g.scrollHeight - 1200) {
    appendProductCards(GRID_BATCH);
  }
}
productsGrid.addEventListener('scroll', fillProductGrid, { passive: true });

// Kick off the client-only 3D preview for a catalog item. The client hides the
// catalog and shows the preview HUD; nothing is sent to the server.
function startPreview(item) {
  if (!item || !item.model) return;
  fetch('https://prompt_youtool_store_system/startPreview', {
    method: 'POST',
    body: JSON.stringify({ model: item.model, name: item.name || item.model })
  }).catch(() => {});
}

// Quick-add feedback: spin the + and morph it into a green check, then settle
// back to a + so the button is reusable.
function quickAddConfirm(btn) {
  if (!btn) return;
  const icon = btn.querySelector('i');
  btn.classList.remove('card-add-added');
  void btn.offsetWidth; // restart the animation on rapid re-clicks
  btn.classList.add('card-add-added');
  if (icon) icon.className = 'fas fa-check';
  clearTimeout(btn._addRevert);
  btn._addRevert = setTimeout(() => {
    btn.classList.remove('card-add-added');
    const ic = btn.querySelector('i');
    if (ic) ic.className = 'fas fa-plus';
  }, 1100);
}

// Restart a short-lived animation class (removed on animationend — see the
// delegated listeners near the bottom of the file)
function flashAnimation(el, className) {
  if (!el) return;
  el.classList.remove(className);
  void el.offsetWidth; // force reflow so the animation restarts on rapid clicks
  el.classList.add(className);
}

// Bounce the header cart badge
function bumpCartBadge() {
  flashAnimation(cartCount, 'bump');
}

// Render Sets Grid (customer "Furniture Sets" browse — reuses #products-grid)
function renderSetsGrid(resultCountEl) {
  const defs = Object.values(setsDefs || {})
    .slice()
    .sort((a, b) => String(a.name || '').localeCompare(String(b.name || '')));

  // Search filters sets by name (case-insensitive)
  let list = defs;
  if (searchQuery) {
    const query = searchQuery.toLowerCase();
    list = defs.filter(def => String(def.name || '').toLowerCase().includes(query));
  }

  if (resultCountEl) {
    resultCountEl.textContent = list.length === 1 ? t('shop_count_set', list.length) : t('shop_count_sets', list.length);
  }

  if (list.length === 0) {
    productsGrid.innerHTML = '<div class="empty-state"><i class="fas fa-layer-group"></i>' + escapeHtml(t('shop_no_sets_match')) + '</div>';
    return;
  }

  const catItems = (catalog && catalog.items) ? catalog.items : [];
  let html = '';
  list.forEach(def => {
    const entries = def.items || [];

    // Totals — same math as the manager console
    let total = 0, corpBase = 0;
    entries.forEach(entry => {
      const catItem = catItems.find(i => i.id === entry.catalogItemId);
      if (catItem) {
        total += (catItem.price || 0) * (entry.quantity || 1);
        corpBase += (catItem.corpBase || 0) * (entry.quantity || 1);
      }
    });
    const discount = Number(def.discount) || 0;
    // same as checkout: never below the corporate cost
    const discounted = Math.max(Math.min(corpBase, total), Math.floor(total * (1 - discount / 100)));
    const savings = total - discounted;

    // 2x2 image collage from the set's first items (placeholder cube when no image)
    let cells = '';
    for (let c = 0; c < 4; c++) {
      const entry = entries[c];
      const catItem = entry ? catItems.find(i => i.id === entry.catalogItemId) : null;
      if (catItem && catItem.image) {
        cells += `<div class="set-img-cell"><img src="../${escapeHtml(catItem.image)}" alt="" onerror="this.src=''"></div>`;
      } else {
        cells += '<div class="set-img-cell"><i class="fas fa-cube"></i></div>';
      }
    }

    const displayName = def.name || def.setId;
    html += `
      <div class="set-card" data-set-id="${escapeHtml(def.setId)}">
        <div class="set-card-images">
          ${cells}
          ${discount > 0 ? `<span class="set-discount-badge">-${discount}%</span>` : ''}
        </div>
        <div class="set-card-body">
          <div class="set-card-name" title="${escapeHtml(displayName)}">${escapeHtml(displayName)}</div>
          <div class="set-card-meta"><i class="fas fa-cube"></i>${escapeHtml(entries.length !== 1 ? t('shop_count_items', entries.length) : t('shop_count_item', entries.length))}</div>
          <div class="set-card-pricing">
            <span class="set-card-price">${fmtPrice(discounted)}</span>
            ${discount > 0 ? `<span class="set-card-was">${fmtPrice(total)}</span>` : ''}
            ${savings > 0 ? `<span class="set-card-save">${escapeHtml(t('shop_save_amount', fmtPrice(savings)))}</span>` : ''}
          </div>
        </div>
      </div>
    `;
  });

  productsGrid.innerHTML = html;

  // Card click → existing customer set detail overlay (instanceId intentionally omitted)
  productsGrid.querySelectorAll('.set-card').forEach(el => {
    el.addEventListener('click', function(event) {
      event.stopPropagation();
      playSound('click');
      showSetDetail(this.dataset.setId);
    });
  });
}

// Format display name
function formatDisplayName(name) {
  if (!name) return 'Unknown';
  // Remove common prefixes
  let cleaned = name
    .replace(/^(prop_|v_res_|apa_mp_h_|hei_prop_|h4_prop_|i45pt_youtool_)/gi, '')
    .replace(/_/g, ' ')
    .replace(/\d+$/g, '')
    .trim();
  
  // Title case
  return cleaned
    .split(' ')
    .map(word => word.charAt(0).toUpperCase() + word.slice(1).toLowerCase())
    .join(' ');
}

function formatLabel(value) {
  if (!value || typeof value !== 'string') return '';
  return value
    .replace(/_/g, ' ')
    .replace(/\s+/g, ' ')
    .trim()
    .split(' ')
    .map(word => word.charAt(0).toUpperCase() + word.slice(1).toLowerCase())
    .join(' ');
}

function hideFilterPopovers() {
  if (subcategoryPopover) subcategoryPopover.classList.add('hidden');
  if (pricePopover) pricePopover.classList.add('hidden');
}

function togglePopover(targetPopover) {
  if (!targetPopover) return;
  const isHidden = targetPopover.classList.contains('hidden');
  hideFilterPopovers();
  if (isHidden) targetPopover.classList.remove('hidden');
}

function updateSubcategoryLabel() {
  if (!subcategoryFilterLabel) return;
  if (currentSubcategory === 'all') {
    subcategoryFilterLabel.textContent = t('shop_subcategory');
    return;
  }
  subcategoryFilterLabel.textContent = currentSubcategory;
}

function updatePriceLabel() {
  if (!priceFilterLabel) return;
  if (!priceRange || priceRange.max === '0') {
    priceFilterLabel.textContent = t('ui_price');
    return;
  }
  const maxVal = Number(priceRange.max || 0);
  if (priceMode === 'max' && Number(priceValue) === maxVal) {
    priceFilterLabel.textContent = t('ui_price');
    return;
  }
  const label = priceMode === 'min' ? `≥ ${fmtPrice(priceValue)}` : `≤ ${fmtPrice(priceValue)}`;
  priceFilterLabel.textContent = label;
}

function updatePriceModeButtons() {
  if (priceModeMax) {
    priceModeMax.classList.toggle('active', priceMode === 'max');
  }
  if (priceModeMin) {
    priceModeMin.classList.toggle('active', priceMode === 'min');
  }
}

function initPriceRange() {
  if (!catalog || !catalog.items || !priceRange) return;
  const max = catalog.items.reduce((val, item) => {
    const price = Number(item.price || 0);
    return Number.isNaN(price) ? val : Math.max(val, price);
  }, 0);
  const safeMax = Math.max(0, Math.ceil(max));
  priceRange.max = String(safeMax);
  if (priceValue === 0) {
    priceValue = safeMax;
  }
  priceRange.value = String(priceValue);
  if (priceRangeValue) priceRangeValue.textContent = Number(priceValue || 0).toLocaleString('en-US');
  updatePriceLabel();
  updatePriceModeButtons();
}

// Show Item Detail
function showItemDetail(itemId) {
  const item = catalog.items.find(i => i.id === itemId)
            || catalog.items.find(i => i.model === itemId);
  if (!item) return;
  
  selectedItem = item;
  const displayName = item.name || item.model || item.id;
  const price = fmtPrice(item.price);
  const imageSrc = item.image ? `../${item.image}` : '';
  const categoryLabel = item.category || t('shop_misc');
  const subcategoryLabel = item.subcategory;
  
  itemDetail.innerHTML = `
    <div class="panel-header">
      <i class="fas fa-info-circle mr-2"></i>
      <span>${escapeHtml(t('shop_item_details'))}</span>
    </div>
    <div class="item-detail-content">
      ${imageSrc ? `<img src="${escapeHtml(imageSrc)}" alt="${escapeHtml(displayName)}" class="detail-image" onerror="this.src=''">` : '<div class="detail-image"></div>'}
      <div class="detail-category">${escapeHtml(categoryLabel)}${subcategoryLabel ? ' · ' + escapeHtml(subcategoryLabel) : ''}</div>
      <div class="detail-name">${escapeHtml(displayName)}</div>
      ${subcategoryLabel ? `<div class="detail-tags"><span class="tag tag-subcategory">${escapeHtml(subcategoryLabel)}</span></div>` : ''}
      <div class="detail-price">${price}</div>
      <div class="qty-row">
        <span class="qty-label">${escapeHtml(t('ui_quantity'))}</span>
        <div class="qty-stepper">
          <button id="detail-qty-minus" type="button">−</button>
          <span class="qty-val" id="detail-qty-val">1</span>
          <button id="detail-qty-plus" type="button">+</button>
        </div>
      </div>
      <button class="detail-add-btn" id="detail-add-btn">
        <i class="fas fa-cart-plus mr-2"></i>${escapeHtml(t('shop_add_to_cart'))}
      </button>
      <button class="detail-preview-btn" id="detail-preview-btn">
        <i class="fas fa-cube mr-2"></i>${escapeHtml(t('shop_preview_3d'))}
      </button>
      <button class="detail-back-btn" id="detail-back-btn">
        <i class="fas fa-arrow-left mr-2"></i>${escapeHtml(t('shop_back_to_cart'))}
      </button>
    </div>
  `;

  // Show the side panel overlay for item detail
  const sidePanel = document.getElementById('side-panel');
  sidePanel.classList.remove('panel-hidden');
  itemDetail.classList.remove('hidden');
  cartPanel.classList.add('hidden');

  // Add handlers — stepper edits the pre-add quantity, or the live CART
  // quantity once the item is in the cart (F4)
  detailPreQty = 1;
  const detailQtyVal = document.getElementById('detail-qty-val');

  document.getElementById('detail-qty-minus').addEventListener('click', function() {
    playSound('click');
    const entry = cartEntryFor(item.id);
    if (entry) {
      updateQuantity(item.id, (entry.quantity || 1) - 1);
    } else if (detailPreQty > 1) {
      detailPreQty--;
      detailQtyVal.textContent = String(detailPreQty);
    }
  });

  document.getElementById('detail-qty-plus').addEventListener('click', function() {
    playSound('click');
    const entry = cartEntryFor(item.id);
    if (entry) {
      updateQuantity(item.id, (entry.quantity || 1) + 1);
    } else if (detailPreQty < 99) {
      detailPreQty++;
      detailQtyVal.textContent = String(detailPreQty);
    }
  });

  const detailAddBtn = document.getElementById('detail-add-btn');
  detailAddBtn.addEventListener('click', function() {
    if (cartEntryFor(item.id)) return; // already in cart — the stepper adjusts quantity
    addToCart(item.id, detailPreQty).then(ok => {
      if (ok) {
        detailPreQty = 1;
        bumpCartBadge();
        flashAnimation(document.getElementById('detail-add-btn'), 'btn-added-pop');
      }
    });
  });
  detailAddBtn.addEventListener('animationend', function() {
    this.classList.remove('btn-added-pop');
  });

  document.getElementById('detail-preview-btn').addEventListener('click', function() {
    playSound('click');
    startPreview(item);
  });

  document.getElementById('detail-back-btn').addEventListener('click', function() {
    playSound('click');
    showCartPanel();
  });

  // Reflect current cart state (item may already be in the cart)
  refreshDetailCartState();
}

// F4 — find the (non-set) cart entry for an item
function cartEntryFor(itemId) {
  return cart.find(c => c.type !== 'set' && c.id === itemId);
}

// F4 — sync the detail panel's add button + stepper with the cart.
// Derived from the cart array; safe no-op when no item detail is rendered.
function refreshDetailCartState() {
  if (!selectedItem) return;
  const btn = document.getElementById('detail-add-btn');
  const qtyVal = document.getElementById('detail-qty-val');
  if (!btn || !qtyVal) return;
  const entry = cartEntryFor(selectedItem.id);
  if (entry) {
    btn.classList.add('in-cart');
    btn.innerHTML = `<i class="fas fa-check mr-2"></i>${escapeHtml(t('shop_in_cart', entry.quantity || 1))}`;
    qtyVal.textContent = String(entry.quantity || 1);
  } else {
    btn.classList.remove('in-cart');
    btn.innerHTML = '<i class="fas fa-cart-plus mr-2"></i>' + escapeHtml(t('shop_add_to_cart'));
    qtyVal.textContent = String(detailPreQty);
  }
}

// Show Cart Panel (overlay)
function showCartPanel() {
  selectedItem = null;
  itemDetail.classList.add('hidden');
  cartPanel.classList.remove('hidden');
  // Show the side panel overlay
  const sidePanel = document.getElementById('side-panel');
  sidePanel.classList.remove('panel-hidden');
  cartPanelVisible = true;
}

// Hide Cart Panel (slide out)
function hideCartPanel() {
  const sidePanel = document.getElementById('side-panel');
  sidePanel.classList.add('panel-hidden');
  cartPanelVisible = false;
}

// Toggle Cart Panel
function toggleCartPanel() {
  playSound('click');
  const sidePanel = document.getElementById('side-panel');
  
  if (selectedItem) {
    // If viewing item detail, switch to cart view
    showCartPanel();
  } else if (cartPanelVisible) {
    // Cart is visible, hide it
    hideCartPanel();
  } else {
    // Cart is hidden, show it
    showCartPanel();
  }
}

// Focus Item (from targeting)
function focusItem(itemId) {
  showItemDetail(itemId);
}

// Add to Cart — always posts { itemId, quantity } with a numeric quantity.
// Returns a promise resolving true/false so callers (detail panel) can react.
function addToCart(itemId, quantity = 1) {
  const catItem = ((window.CATALOG_DATA && window.CATALOG_DATA.items) || []).find(i => i.id === itemId);
  if (catItem && unitsInStock(catItem) <= 0) {
    showToast(t('shop_out_of_stock'), true);
    return Promise.resolve();
  }
  const qty = Math.max(1, Math.floor(Number(quantity) || 1));
  return fetch('https://prompt_youtool_store_system/addToCart', {
    method: 'POST',
    body: JSON.stringify({ itemId: itemId, quantity: qty })
  })
  .then(response => response.json())
  .then(data => {
    if (data.ok) {
      cart = data.cart;
      renderCart();
      playSound('addToCart');
      showToast(t('shop_added_to_cart'));
      return true;
    }
    playSound('error');
    showToast(data.error || t('shop_add_failed'), true);
    return false;
  })
  .catch(() => {
    playSound('error');
    showToast(t('shop_add_error'), true);
    return false;
  });
}

// Remove from Cart
function removeFromCart(itemId) {
  fetch('https://prompt_youtool_store_system/removeFromCart', {
    method: 'POST',
    body: JSON.stringify({ itemId })
  })
  .then(response => response.json())
  .then(data => {
    if (data.ok) {
      cart = data.cart;
      renderCart();
    }
  })
  .catch(() => {});
}

// Update Quantity
function updateQuantity(itemId, quantity) {
  fetch('https://prompt_youtool_store_system/updateQuantity', {
    method: 'POST',
    body: JSON.stringify({ itemId, quantity: Number(quantity) || 0 })
  })
  .then(response => response.json())
  .then(data => {
    if (data.ok) {
      cart = data.cart;
      renderCart();
    }
  })
  .catch(() => {});
}

// Render Cart
function renderCart() {
  // Update cart count — sets count as 1 entry
  const totalItems = cart.reduce((sum, item) => {
    if (item.type === 'set') return sum + 1;
    return sum + (item.quantity || 1);
  }, 0);
  cartCount.textContent = totalItems;

  // Calculate total
  const total = cart.reduce((sum, item) => {
    if (item.type === 'set') return sum + (item.discountedTotal || 0);
    return sum + (item.price || 0) * (item.quantity || 1);
  }, 0);
  cartTotalPrice.textContent = fmtPrice(total);

  // F4 — keep the open item detail's button/stepper in sync with the cart
  refreshDetailCartState();

  // Render cart items
  if (cart.length === 0) {
    cartItems.innerHTML = '<div class="empty-state"><i class="fas fa-shopping-cart"></i>' + escapeHtml(t('shop_cart_empty')) + '</div>';
    return;
  }

  let html = '';
  cart.forEach(item => {
    if (item.type === 'set') {
      const itemCount = (item.items || []).reduce((s, i) => s + (i.quantity || 1), 0);
      const isExpanded = expandedCartSets.has(item.setId);

      // F1 — inline breakdown of the set's items (names/prices resolved from
      // the entry itself, falling back to the catalog)
      const subRows = (item.items || []).map(sub => {
        const cid = sub.catalogItemId || sub.id;
        const catItem = (catalog && catalog.items) ? catalog.items.find(i => i.id === cid) : null;
        const subName = sub.name || (catItem ? (catItem.name || catItem.model) : cid) || t('shop_item');
        const subPrice = (sub.price !== undefined && sub.price !== null) ? sub.price : (catItem ? catItem.price : 0);
        const subQty = sub.quantity || 1;
        return `
          <div class="cart-set-sub-item">
            <span class="cart-set-sub-name" title="${escapeHtml(subName)}">${escapeHtml(subName)}</span>
            <span class="cart-set-sub-qty">×${escapeHtml(subQty)}</span>
            <span class="cart-set-sub-price">${fmtPrice((Number(subPrice) || 0) * subQty)}</span>
          </div>`;
      }).join('');

      html += `
        <div class="cart-item cart-item-set ${isExpanded ? 'set-expanded' : ''}" data-set-id="${escapeHtml(item.setId)}">
          <div class="cart-set-icon"><i class="fas fa-layer-group"></i></div>
          <div class="cart-item-info">
            <div class="cart-item-name" title="${escapeHtml(item.name)}">
              <span class="set-badge">${escapeHtml(t('shop_set_badge'))}</span> ${escapeHtml(item.name)}
            </div>
            <div class="cart-item-price">
              ${item.discount > 0 ? `<span class="cart-set-original">${fmtPrice(item.originalTotal)}</span>` : ''}
              <span class="cart-set-discounted">${fmtPrice(item.discountedTotal)}</span>
              ${item.discount > 0 ? `<span class="cart-set-discount-pill">-${escapeHtml(item.discount)}%</span>` : ''}
            </div>
            <div class="cart-set-meta cart-set-toggle" data-set-id="${escapeHtml(item.setId)}">
              ${escapeHtml(itemCount !== 1 ? t('shop_set_included_many', itemCount) : t('shop_set_included_one', itemCount))}
              <i class="fas fa-chevron-down cart-set-chevron"></i>
            </div>
          </div>
          <button class="cart-item-remove" data-set-id="${escapeHtml(item.setId)}">
            <i class="fas fa-trash"></i>
          </button>
          <div class="cart-set-items ${isExpanded ? '' : 'hidden'}">${subRows}</div>
        </div>
      `;
    } else {
      const displayName = item.name || item.model || item.id;
      const imageSrc = item.image ? `../${item.image}` : '';
      const price = fmtPrice(item.price);

      html += `
        <div class="cart-item" data-id="${escapeHtml(item.id)}">
          ${imageSrc ? `<img src="${escapeHtml(imageSrc)}" alt="${escapeHtml(displayName)}" class="cart-item-image" onerror="this.src=''">` : '<div class="cart-item-image"></div>'}
          <div class="cart-item-info">
            <div class="cart-item-name" title="${escapeHtml(displayName)}">${escapeHtml(displayName)}</div>
            <div class="cart-item-price">${price}</div>
          </div>
          <div class="cart-item-qty">
            <button class="qty-btn qty-minus" data-id="${escapeHtml(item.id)}">-</button>
            <span class="qty-value">${escapeHtml(item.quantity || 1)}</span>
            <button class="qty-btn qty-plus" data-id="${escapeHtml(item.id)}">+</button>
          </div>
          <button class="cart-item-remove" data-id="${escapeHtml(item.id)}">
            <i class="fas fa-trash"></i>
          </button>
        </div>
      `;
    }
  });

  cartItems.innerHTML = html;

  // Add handlers — individual items
  cartItems.querySelectorAll('.qty-minus').forEach(el => {
    el.addEventListener('click', function() {
      playSound('click');
      const itemId = this.dataset.id;
      const item = cart.find(i => i.id === itemId);
      if (item) {
        updateQuantity(itemId, (item.quantity || 1) - 1);
      }
    });
  });

  cartItems.querySelectorAll('.qty-plus').forEach(el => {
    el.addEventListener('click', function() {
      playSound('click');
      const itemId = this.dataset.id;
      const item = cart.find(i => i.id === itemId);
      if (item) {
        updateQuantity(itemId, (item.quantity || 1) + 1);
      }
    });
  });

  cartItems.querySelectorAll('.cart-item-remove').forEach(el => {
    el.addEventListener('click', function() {
      playSound('click');
      const setId = this.dataset.setId;
      if (setId) {
        removeSetFromCart(setId);
      } else {
        removeFromCart(this.dataset.id);
      }
    });
  });

  // F1 — expand/collapse a set entry's item breakdown
  cartItems.querySelectorAll('.cart-set-toggle').forEach(el => {
    el.addEventListener('click', function(event) {
      // renderCart() below detaches this node; without stopPropagation the
      // click bubbles to the uiBody outside-click handler, which then can't
      // find #side-panel on the detached target and folds the cart panel.
      event.stopPropagation();
      playSound('click');
      const setId = this.dataset.setId;
      if (expandedCartSets.has(setId)) {
        expandedCartSets.delete(setId);
      } else {
        expandedCartSets.add(setId);
      }
      renderCart();
    });
  });
}

// Remove set from cart
function removeSetFromCart(setId) {
  fetch('https://prompt_youtool_store_system/removeSetFromCart', {
    method: 'POST',
    body: JSON.stringify({ setId })
  }).then(r => r.json()).then(data => {
    if (data.ok) {
      // Cart will be synced via event
    }
  }).catch(() => {});
}

// Checkout Modal
function openCheckoutModal() {
  if (cart.length === 0) {
    showToast(t('shop_cart_empty_toast'), true);
    return;
  }

  const checkoutItems = document.getElementById('checkout-items');
  const checkoutTotalPrice = document.getElementById('checkout-total-price');

  // Calculate total (sets use discountedTotal)
  const total = cart.reduce((sum, item) => {
    if (item.type === 'set') return sum + (item.discountedTotal || 0);
    return sum + (item.price || 0) * (item.quantity || 1);
  }, 0);
  checkoutTotalPrice.textContent = fmtPrice(total);

  // Render items
  let html = '';
  cart.forEach(item => {
    if (item.type === 'set') {
      html += `
        <div class="checkout-item checkout-item-set">
          <span><i class="fas fa-layer-group"></i> ${escapeHtml(item.name)}${item.discount > 0 ? ` <small>(-${escapeHtml(item.discount)}%)</small>` : ''}</span>
          <span>${fmtPrice(item.discountedTotal)}</span>
        </div>
      `;
    } else {
      const displayName = item.name || item.model || item.id;
      const itemTotal = (item.price || 0) * (item.quantity || 1);
      html += `
        <div class="checkout-item">
          <span>${escapeHtml(displayName)} x${escapeHtml(item.quantity || 1)}</span>
          <span>${fmtPrice(itemTotal)}</span>
        </div>
      `;
    }
  });

  checkoutItems.innerHTML = html;
  checkoutModal.classList.remove('hidden');
}

function closeCheckoutModal() {
  checkoutModal.classList.add('hidden');
}

// House Selection Modal
const houseSelectModal = document.getElementById('house-select-modal');

function showHouseSelectModal(houses, total) {
  const listEl = document.getElementById('house-select-list');
  const totalEl = document.getElementById('house-select-total');

  totalEl.innerHTML = '<i class="fas fa-info-circle mr-2"></i>' +
    escapeHtml(t('shop_house_select_prompt', '{total}')).replace('{total}', () => '<strong>' + escapeHtml(fmtPrice(total)) + '</strong>');

  let html = '';
  houses.forEach(function(house) {
    html += '<div class="house-option" data-house-id="' + escapeHtml(house.id) + '">' +
      '<div class="house-option-icon"><i class="fas fa-house"></i></div>' +
      '<div class="house-option-info">' +
        '<div class="house-option-name">' + escapeHtml(house.name || t('shop_property')) + '</div>' +
        (house.address ? '<div class="house-option-addr">' + escapeHtml(house.address) + '</div>' : '') +
      '</div>' +
      '<i class="fas fa-chevron-right house-option-arrow"></i>' +
    '</div>';
  });

  listEl.innerHTML = html;
  houseSelectModal.classList.remove('hidden');

  listEl.querySelectorAll('.house-option').forEach(function(el) {
    el.addEventListener('click', function() {
      playSound('click');
      selectHouseOption(this.dataset.houseId);
    });
  });
}

function closeHouseSelectModal() {
  houseSelectModal.classList.add('hidden');
}

function selectHouseOption(houseId) {
  closeHouseSelectModal();
  showProcessing();
  fetch('https://prompt_youtool_store_system/tabletSelectHouse', {
    method: 'POST',
    body: JSON.stringify({ houseId: houseId })
  }).catch(() => {});
}

function cancelHouseSelect() {
  closeHouseSelectModal();
  fetch('https://prompt_youtool_store_system/tabletCancelHouseSelect', {
    method: 'POST',
    body: JSON.stringify({})
  }).catch(() => {});
}

// Confirm Checkout
function confirmCheckout() {
  // Show the processing overlay immediately. If the server needs a house
  // pick first, the 'selectHouse' handler hides it again; otherwise it stays
  // up until 'checkoutSuccess'/'checkoutFailed'.
  showProcessing();
  fetch('https://prompt_youtool_store_system/checkout', {
    method: 'POST',
    body: JSON.stringify({})
  })
  .then(response => response.json())
  .then(data => {
    // Result handled by NUI message
  })
  .catch(() => {});
}

// Show Toast (green success / red error — matches --yt-good / --yt-bad)
function showToast(message, isError = false) {
  toastMessage.textContent = message;
  toast.style.background = isError ? '#b8473b' : '#2e7d32';
  toast.classList.remove('hidden');
  
  setTimeout(() => {
    toast.classList.add('hidden');
  }, 3000);
}

// Clear Cart
function clearCart() {
  fetch('https://prompt_youtool_store_system/clearCart', {
    method: 'POST',
    body: JSON.stringify({})
  })
  .then(response => response.json())
  .then(data => {
    if (data.ok) {
      cart = [];
      renderCart();
      showToast(t('shop_cart_cleared'));
    }
  })
  .catch(() => {});
}

// Event Listeners
document.getElementById('close-btn').addEventListener('click', function() {
  playSound('click');
  fetch('https://prompt_youtool_store_system/close', {
    method: 'POST',
    body: JSON.stringify({})
  }).catch(() => {});
});

document.getElementById('cart-toggle').addEventListener('click', function() {
  toggleCartPanel();
});

// F2/F3 — drop short-lived animation classes when their animation finishes.
// Delegated on the grid because cards/buttons are re-created on every render.
productsGrid.addEventListener('animationend', function(event) {
  const t = event.target;
  if (!t || !t.classList) return;
  t.classList.remove('card-add-pop');
  t.classList.remove('card-pressed');
});

cartCount.addEventListener('animationend', function() {
  cartCount.classList.remove('bump');
});

document.getElementById('close-cart-panel').addEventListener('click', function() {
  playSound('click');
  hideCartPanel();
});

document.getElementById('checkout-btn').addEventListener('click', function() {
  playSound('click');
  openCheckoutModal();
});

// Clear cart now asks for confirmation first (it wipes the whole cart)
const confirmClearModal = document.getElementById('confirm-clear-modal');
function closeConfirmClear() { if (confirmClearModal) confirmClearModal.classList.add('hidden'); }

document.getElementById('clear-cart-btn').addEventListener('click', function() {
  playSound('click');
  if (cart.length === 0) return;
  if (confirmClearModal) confirmClearModal.classList.remove('hidden');
});
document.getElementById('confirm-clear-no').addEventListener('click', function() {
  playSound('click');
  closeConfirmClear();
});
document.getElementById('close-confirm-clear').addEventListener('click', function() {
  playSound('click');
  closeConfirmClear();
});
document.getElementById('confirm-clear-yes').addEventListener('click', function() {
  playSound('click');
  closeConfirmClear();
  clearCart();
});

document.getElementById('close-checkout').addEventListener('click', function() {
  playSound('click');
  closeCheckoutModal();
});
document.getElementById('cancel-checkout').addEventListener('click', function() {
  playSound('click');
  closeCheckoutModal();
});
document.getElementById('confirm-checkout').addEventListener('click', function() {
  playSound('click');
  confirmCheckout();
});

document.getElementById('close-house-select').addEventListener('click', function() {
  playSound('click');
  cancelHouseSelect();
});
document.getElementById('cancel-house-select').addEventListener('click', function() {
  playSound('click');
  cancelHouseSelect();
});

// Close cart/product panel when clicking main screen
if (uiBody) {
  uiBody.addEventListener('click', function(event) {
    // Ignore clicks inside the side panel
    if (event.target.closest('#side-panel')) return;
    // Ignore the stray in-world select-click that just opened a focus detail
    if (Date.now() - lastFocusOpenAt < 600) return;
    // Ignore clicks when checkout modal is open
    if (!checkoutModal.classList.contains('hidden')) return;
    if (selectedItem || cartPanelVisible) {
      hideCartPanel();
      selectedItem = null;
    }
  });
}

// Search
searchInput.addEventListener('input', function() {
  searchQuery = this.value;
  if (searchClear) {
    searchClear.classList.toggle('hidden', searchQuery.length === 0);
  }
  renderProducts();
});

if (searchClear) {
  searchClear.addEventListener('click', function() {
    playSound('click');
    searchQuery = '';
    searchInput.value = '';
    searchClear.classList.add('hidden');
    renderProducts();
  });
}

if (subcategoryFilterBtn) {
  subcategoryFilterBtn.addEventListener('click', function(event) {
    event.stopPropagation();
    playSound('click');
    togglePopover(subcategoryPopover);
  });
}

if (priceFilterBtn) {
  priceFilterBtn.addEventListener('click', function(event) {
    event.stopPropagation();
    playSound('click');
    togglePopover(pricePopover);
  });
}

// Sort button — cycles through SORT_MODES
const sortBtn = document.getElementById('sort-btn');

function updateSortButton() {
  if (!sortBtn) return;
  const mode = SORT_MODES[sortMode];
  const iconEl = sortBtn.querySelector('i');
  const labelEl = document.getElementById('sort-btn-label');
  if (iconEl) iconEl.className = 'fas ' + mode.icon;
  // data-i18n follows the mode so applyI18n() on the next open keeps the current label
  if (labelEl) { labelEl.textContent = t(mode.label); labelEl.dataset.i18n = mode.label; }
}

if (sortBtn) {
  sortBtn.addEventListener('click', function(event) {
    event.stopPropagation();
    playSound('click');
    sortMode = (sortMode + 1) % SORT_MODES.length;
    updateSortButton();
    hideFilterPopovers();
    renderProducts();
  });
}

document.addEventListener('click', function(event) {
  if (event.target.closest('.filter-mini') || event.target.closest('.filter-popover')) {
    return;
  }
  hideFilterPopovers();
});

if (priceRange) {
  priceRange.addEventListener('input', function() {
    priceValue = Number(this.value || 0);
    if (priceRangeValue) priceRangeValue.textContent = Number(priceValue || 0).toLocaleString('en-US');
    updatePriceLabel();
    renderProducts();
  });
}

if (priceModeMax) {
  priceModeMax.addEventListener('click', function(event) {
    event.stopPropagation();
    playSound('click');
    priceMode = 'max';
    updatePriceModeButtons();
    updatePriceLabel();
    renderProducts();
  });
}

if (priceModeMin) {
  priceModeMin.addEventListener('click', function(event) {
    event.stopPropagation();
    playSound('click');
    priceMode = 'min';
    updatePriceModeButtons();
    updatePriceLabel();
    renderProducts();
  });
}

if (clearFiltersBtn) {
  clearFiltersBtn.addEventListener('click', function() {
    playSound('click');
    currentSubcategory = 'all';
    priceMode = 'max';
      priceValue = priceRange ? Number(priceRange.max || 0) : 0;
    searchQuery = '';
    if (searchInput) searchInput.value = '';
    if (searchClear) searchClear.classList.add('hidden');
      if (priceRange) priceRange.value = String(priceValue);
      if (priceRangeValue) priceRangeValue.textContent = Number(priceValue || 0).toLocaleString('en-US');
    updateSubcategoryLabel();
    updatePriceLabel();
    updatePriceModeButtons();
    hideFilterPopovers();
    renderProducts();
  });
}

// ============================================
// SETS — Customer Detail Overlay
// ============================================
function showSetDetail(setId, instanceId) {
  fetch('https://prompt_youtool_store_system/getSetDetail', {
    method: 'POST',
    body: JSON.stringify({ setId })
  })
  .then(r => r.json())
  .then(data => {
    if (!data.ok || !data.detail) {
      showToast(t('shop_set_load_failed'), true);
      return;
    }
    renderSetOverlay(data.detail, instanceId);
  })
  .catch(() => {
    showToast(t('shop_set_load_failed'), true);
  });
}

function renderSetOverlay(detail, instanceId) {
  const def = detail.definition;
  if (!def) return;

  const sidePanel = document.getElementById('side-panel');
  sidePanel.classList.remove('panel-hidden');
  itemDetail.classList.remove('hidden');
  cartPanel.classList.add('hidden');

  let itemsHtml = '';
  (def.items || []).forEach(entry => {
    const catItem = catalog && catalog.items ? catalog.items.find(i => i.id === entry.catalogItemId) : null;
    const name = catItem ? catItem.name : entry.catalogItemId;
    const price = catItem ? fmtPrice(catItem.price) : '???';
    const img = catItem && catItem.image ? `../${catItem.image}` : '';
    itemsHtml += `
      <div class="set-detail-item">
        ${img ? `<img src="${escapeHtml(img)}" class="set-detail-item-img" onerror="this.src=''">` : '<div class="set-detail-item-img"></div>'}
        <div class="set-detail-item-info">
          <div class="set-detail-item-name">${escapeHtml(name)}</div>
          <div class="set-detail-item-price">${price} x${escapeHtml(entry.quantity)}</div>
        </div>
      </div>
    `;
  });

  const savings = detail.originalTotal - detail.discountedTotal;

  itemDetail.innerHTML = `
    <div class="panel-header">
      <i class="fas fa-layer-group mr-2"></i>
      <span>${escapeHtml(t('shop_furniture_set'))}</span>
    </div>
    <div class="item-detail-content set-detail-content">
      <div class="set-detail-header">
        <div class="detail-name">${escapeHtml(def.name)}</div>
        ${def.discount > 0 ? `<div class="set-detail-badge">-${escapeHtml(def.discount)}%</div>` : ''}
      </div>
      <div class="set-detail-pricing">
        ${def.discount > 0 ? `<div class="set-detail-original">${fmtPrice(detail.originalTotal)}</div>` : ''}
        <div class="set-detail-final">${fmtPrice(detail.discountedTotal)}</div>
        ${savings > 0 ? `<div class="set-detail-savings">${escapeHtml(t('shop_save_amount', fmtPrice(savings)))}</div>` : ''}
      </div>
      <div class="set-detail-items-label">${escapeHtml(t('shop_includes'))}</div>
      <div class="set-detail-items">${itemsHtml}</div>
      <button class="detail-add-btn" id="set-add-btn">
        <i class="fas fa-cart-plus mr-2"></i>${escapeHtml(t('shop_add_set_to_cart'))}
      </button>
      <button class="detail-back-btn" id="set-back-btn">
        <i class="fas fa-arrow-left mr-2"></i>${escapeHtml(t('shop_back_to_cart'))}
      </button>
    </div>
  `;

  document.getElementById('set-add-btn').addEventListener('click', function() {
    playSound('addToCart');
    fetch('https://prompt_youtool_store_system/addSetToCart', {
      method: 'POST',
      body: JSON.stringify({ setId: def.setId, instanceId: instanceId })
    }).then(r => r.json()).then(data => {
      if (data.ok) {
        showToast(t('shop_set_added'));
        bumpCartBadge();
      }
    }).catch(() => {});
  });

  document.getElementById('set-back-btn').addEventListener('click', function() {
    playSound('click');
    showCartPanel();
  });
}

// This page holds no catalog yet, and the client only re-sends it when it changes.
fetch('https://prompt_youtool_store_system/uiLoaded', {
  method: 'POST',
  body: JSON.stringify({})
}).catch(() => {});

// Debug - open UI in browser
// openUI();


// ============================================================
// MANAGER MODE — login animation + customer ↔ console swap
// ============================================================
(function setupManagerMode() {
  const tabletContent = document.getElementById('tablet-content');
  const mgrOpenBtn    = document.getElementById('manager-open-btn');
  const mgrCloseBtn   = document.getElementById('mgr-close');
  const overlay       = document.getElementById('login-overlay');
  const dotsUser      = document.getElementById('login-dots-user');
  const dotsPass      = document.getElementById('login-dots-pass');
  const status        = document.getElementById('login-status');
  const statusText    = status ? status.querySelector('.login-status-text') : null;
  const progressBar   = document.getElementById('login-progress-bar');

  if (!tabletContent || !mgrOpenBtn || !overlay) return;

  function fillDots(container, count, startMs, perDotMs) {
    container.innerHTML = '';
    for (let i = 0; i < count; i++) {
      const d = document.createElement('span');
      d.className = 'ld';
      d.style.animationDelay = (startMs + i * perDotMs) + 'ms';
      container.appendChild(d);
    }
  }

  function setProgress(pct) {
    if (progressBar) progressBar.style.width = pct + '%';
  }

  function setStatus(text, granted) {
    if (statusText) statusText.textContent = text;
    if (status) status.classList.toggle('granted', !!granted);
  }

  // Who is signing in. Fetched when the animation starts so the name is ready by
  // the time "access granted" lands; falls back to a neutral label if the server
  // can't resolve a character name (standalone, no framework).
  function loadIdentity() {
    return fetch('https://prompt_youtool_store_system/mgrGetSelf', {
      method: 'POST', body: JSON.stringify({})
    })
      .then(r => r.json())
      .catch(() => ({}))
      .then(res => res || {});
  }

  function showIdentity(who) {
    const name = (who && who.name) || t('mgrui_signed_in');
    const role = (who && who.position) || t('mgrui_staff');
    const set = (id, txt) => { const n = document.getElementById(id); if (n) n.textContent = txt; };
    set('login-ident-name', name);
    set('login-ident-role', role);
    const av = document.getElementById('login-ident-avatar');
    if (av) {
      av.textContent = name.split(/\s+/).map(p => p[0] || '').join('').slice(0, 2).toUpperCase() || '?';
    }
    const box = document.getElementById('login-ident');
    if (box) box.classList.add('show');
    // Same identity powers the console header chip.
    set('mgr-user-name', name);
    set('mgr-user-role', role);
    // Real role from now on: stop applyI18n() resetting it to the static fallback on the next open.
    const roleEl = document.getElementById('mgr-user-role');
    if (roleEl) roleEl.removeAttribute('data-i18n');
  }

  function runLoginAnimation(then) {
    overlay.classList.remove('hidden', 'fading-out');
    setStatus(t('mgrui_login_connecting'), false);
    setProgress(0);
    const identBox = document.getElementById('login-ident');
    if (identBox) identBox.classList.remove('show');
    const identity = loadIdentity();

    // Stagger: user dots → pass dots → status updates → progress
    const userCount = parseInt(dotsUser.dataset.dots || '9', 10);
    const passCount = parseInt(dotsPass.dataset.dots || '11', 10);
    fillDots(dotsUser, userCount, 250, 60);
    fillDots(dotsPass, passCount, 250 + userCount * 60 + 200, 55);

    // Phase 1: progress edges in
    setTimeout(() => setProgress(35), 350);
    // Phase 2: handshaking
    setTimeout(() => { setStatus(t('mgrui_login_authenticating'), false); setProgress(65); },
      250 + userCount * 60 + passCount * 55 + 350);
    // Phase 3: granted
    const grantedAt = 250 + userCount * 60 + passCount * 55 + 800;
    setTimeout(() => {
      setStatus(t('mgrui_login_granted'), true);
      setProgress(100);
      identity.then(showIdentity).catch(() => showIdentity(null));
    }, grantedAt);
    // Phase 4: fade out & hand off — held a little longer so the name is readable
    setTimeout(() => {
      overlay.classList.add('fading-out');
      setTimeout(() => {
        overlay.classList.add('hidden');
        overlay.classList.remove('fading-out');
        if (typeof then === 'function') then();
      }, 240);
    }, grantedAt + 1150);
  }

  function enterManagerMode() {
    runLoginAnimation(() => {
      tabletContent.classList.add('manager-mode');
      // Manager module init handles map fit + bindings on first switchTool('map')
      window.dispatchEvent(new CustomEvent('youtool-manager-open'));
    });
  }

  function exitManagerMode() {
    tabletContent.classList.remove('manager-mode');
  }

  function closeTablet() {
    // Match the customer 'close-btn' callback for proper NUI teardown.
    try {
      fetch('https://prompt_youtool_store_system/close', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({}),
      }).catch(() => exitManagerMode());
    } catch (_) {
      // Browser preview fallback — just leave manager mode
      exitManagerMode();
    }
  }

  mgrOpenBtn.addEventListener('click', enterManagerMode);
  if (mgrCloseBtn) mgrCloseBtn.addEventListener('click', exitManagerMode);

  // Browser-only debug helper: press Ctrl+Shift+M to force-open the manager view.
  // FiveM NUI defines GetParentResourceName / invokeNative, so in game the shortcut does nothing.
  const isBrowserPreview = typeof GetParentResourceName !== 'function' && typeof window.invokeNative !== 'function';
  document.addEventListener('keydown', (e) => {
    if (isBrowserPreview && e.ctrlKey && e.shiftKey && (e.key === 'M' || e.key === 'm')) {
      e.preventDefault();
      enterManagerMode();
    }
  });
})();

// ============================================
// GLOBAL THEME TOGGLE (synced between customer + manager via shared localStorage key)
// ============================================
(function setupThemeToggle() {
  const THEME_KEY = 'youtool_manager_theme';
  function getTheme() {
    try { return localStorage.getItem(THEME_KEY) || 'light'; } catch (_) { return 'light'; }
  }
  function applyTheme(t) {
    document.documentElement.setAttribute('data-theme', t);
    var ms = document.getElementById('manager-shell');
    if (ms) ms.setAttribute('data-theme', t);
    try { localStorage.setItem(THEME_KEY, t); } catch (_) {}
  }

  applyTheme(getTheme());

  var btn = document.getElementById('theme-toggle-main');
  if (btn) {
    btn.addEventListener('click', function() {
      var next = getTheme() === 'dark' ? 'light' : 'dark';
      applyTheme(next);
    });
  }
})();

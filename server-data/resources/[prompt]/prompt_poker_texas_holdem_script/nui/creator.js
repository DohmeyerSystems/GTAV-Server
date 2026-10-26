/* =============================================
   Poker Table Creator — NUI Controller
   Gamified flow: List → Mode → Style → Create
   ============================================= */

(function() {
    'use strict';

    // ── State ──────────────────────────────────
    let creatorVisible = false;
    let currentView    = 'list';   // 'list' | 'mode-select' | 'style-select' | 'create'
    let savedTables    = [];
    let editingTable   = null;     // null = new, object = editing
    let creatorMode    = null;     // 'existing' | 'spawn'
    let selectedStyle  = null;     // { id, name, table, chair } from Config.TableStyles
    let tableStyles    = [];       // populated from server
    let tableMarked    = false;
    let tableMarkData  = null;     // { coords, heading, model }
    let chairsMarked   = [];       // array of { index, coords, heading, model }
    let isMarking      = false;    // true when in marking mode (NUI unfocused)
    let markingTarget  = null;     // 'table' | 'chairs' — which card is active
    let confirmCallback = null;    // for delete confirmation

    // ── DOM ────────────────────────────────────
    var creatorApp = document.getElementById('creator-app');

    // ── NUI Communication ──────────────────────
    function creatorSend(endpoint, data) {
        if (typeof GetParentResourceName === 'function') {
            fetch('https://' + GetParentResourceName() + '/' + endpoint, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify(data || {})
            }).catch(function() {});
        } else {
            console.log('[CREATOR MOCK] ->', endpoint, data);
        }
    }

    // ── Message Handler ────────────────────────
    window.addEventListener('message', function(event) {
        var data = event.data;
        if (!data || !data.action) return;
        if (data.action.indexOf('creator:') !== 0) return;

        switch (data.action) {
            case 'creator:show':
                showCreator();
                break;
            case 'creator:hide':
                hideCreator();
                break;
            case 'creator:tableList':
                savedTables = data.tables || [];
                renderTableList();
                break;
            case 'creator:tableStyles':
                tableStyles = data.styles || [];
                break;
            case 'creator:tableMarked':
                tableMarked = true;
                tableMarkData = {
                    coords: [data.coords.x, data.coords.y, data.coords.z],
                    heading: data.heading,
                    model: data.model,
                };
                isMarking = false;
                markingTarget = null;
                renderForm();
                break;
            case 'creator:chairMarked':
                chairsMarked.push({
                    index: data.index,
                    coords: [data.coords.x, data.coords.y, data.coords.z],
                    heading: data.heading,
                    model: data.model,
                });
                renderForm();
                break;
            case 'creator:chairsDone':
                isMarking = false;
                markingTarget = null;
                renderForm();
                break;
            case 'creator:markCancelled':
                isMarking = false;
                markingTarget = null;
                renderForm();
                break;
            case 'creator:chairListUpdate':
                chairsMarked = (data.chairs || []).map(function(c) {
                    return {
                        index: c.index,
                        coords: [c.coords.x, c.coords.y, c.coords.z],
                        heading: c.heading,
                        model: c.model,
                    };
                });
                renderForm();
                break;
            case 'creator:saveSuccess':
                switchToList();
                break;
        }
    });

    // ── ESC handler (capture phase) ───────────
    window.addEventListener('keydown', function(e) {
        if (e.key === 'Escape' && creatorVisible && !isMarking) {
            e.stopImmediatePropagation();
            e.preventDefault();
            if (confirmCallback) {
                closeConfirmDialog();
            } else if (currentView === 'create') {
                if (editingTable) {
                    switchToList();
                } else if (creatorMode === 'spawn') {
                    switchToStyleSelect();
                } else {
                    switchToModeSelect();
                }
            } else if (currentView === 'style-select') {
                switchToModeSelect();
            } else if (currentView === 'mode-select') {
                switchToList();
            } else {
                hideCreator();
                creatorSend('creator:close', {});
            }
        }
        // Enter on the create form = save (unless typing in an input or confirm dialog is open)
        if (e.key === 'Enter' && creatorVisible && !isMarking && currentView === 'create' && !confirmCallback) {
            var tag = document.activeElement && document.activeElement.tagName;
            if (tag === 'INPUT' || tag === 'SELECT' || tag === 'TEXTAREA') {
                document.activeElement.blur();
            }
            e.stopImmediatePropagation();
            e.preventDefault();
            saveTable();
        }
    }, true);

    // ── Show / Hide ────────────────────────────
    function showCreator() {
        creatorVisible = true;
        creatorApp.style.display = 'flex';
        switchToList();
    }

    function hideCreator() {
        creatorVisible = false;
        creatorApp.style.display = 'none';
        isMarking = false;
        confirmCallback = null;
    }

    // ── View switching ─────────────────────────
    function hideAllPanels() {
        document.getElementById('creator-list').style.display = 'none';
        document.getElementById('creator-mode-select').style.display = 'none';
        document.getElementById('creator-style-select').style.display = 'none';
        document.getElementById('creator-create').style.display = 'none';
    }

    function renderNav() {
        var btns = creatorApp.querySelectorAll('.creator-nav-btn');
        btns.forEach(function(btn) {
            var tabName = btn.getAttribute('data-tab');
            var isActive = (tabName === 'list' && currentView === 'list') ||
                           (tabName === 'create' && currentView !== 'list');
            btn.classList.toggle('active', isActive);
        });
    }

    function switchToList() {
        currentView = 'list';
        editingTable = null;
        creatorMode = null;
        selectedStyle = null;
        renderNav();
        hideAllPanels();
        document.getElementById('creator-list').style.display = 'block';
        renderTableList();
    }

    function switchToModeSelect() {
        currentView = 'mode-select';
        editingTable = null;
        creatorMode = null;
        selectedStyle = null;
        renderNav();
        hideAllPanels();
        document.getElementById('creator-mode-select').style.display = 'block';
    }

    function switchToStyleSelect() {
        currentView = 'style-select';
        renderNav();
        hideAllPanels();
        document.getElementById('creator-style-select').style.display = 'block';
        renderStyleCarousel();
    }

    function selectMode(mode) {
        creatorMode = mode;
        if (mode === 'existing') {
            // Existing mode skips style selection (use whatever props are in the world)
            selectedStyle = null;
            switchToCreate(null);
        } else {
            // Spawn mode shows table style picker
            switchToStyleSelect();
        }
    }

    function selectStyle(idx) {
        if (idx >= 0 && idx < tableStyles.length) {
            selectedStyle = tableStyles[idx];
        }
        // Update visual selection
        var cards = document.querySelectorAll('.style-card');
        cards.forEach(function(card, i) {
            card.classList.toggle('selected', i === idx);
        });
    }

    function confirmStyle() {
        if (!selectedStyle && tableStyles.length > 0) {
            selectedStyle = tableStyles[0];
        }
        switchToCreate(null);
    }

    function switchToCreate(tableData) {
        currentView = 'create';
        editingTable = tableData || null;
        renderNav();
        hideAllPanels();
        document.getElementById('creator-create').style.display = 'block';

        // Show/hide step indicator based on editing vs new
        var stepInd = document.getElementById('creator-step-indicator');
        if (stepInd) {
            stepInd.style.display = editingTable ? 'none' : 'flex';
        }

        resetForm(tableData);
        renderForm();
    }

    // ── Style Carousel ─────────────────────────
    function renderStyleCarousel() {
        var carousel = document.getElementById('style-carousel');
        var dotsEl = document.getElementById('carousel-dots');

        if (!tableStyles || tableStyles.length === 0) {
            carousel.innerHTML = '<div style="text-align:center; color:#555; padding:40px 20px; font-size:12px;">No table styles configured</div>';
            dotsEl.innerHTML = '';
            return;
        }

        var html = '';
        for (var i = 0; i < tableStyles.length; i++) {
            var s = tableStyles[i];
            var isSelected = selectedStyle && selectedStyle.id === s.id;
            html += '<div class="style-card' + (isSelected ? ' selected' : '') + '" data-idx="' + i + '" onclick="window._creatorSelectStyle(' + i + ')">';
            html += '  <div class="style-card-image">';
            if (s.image) {
                html += '    <img src="' + escapeHtml(s.image) + '" onerror="this.style.display=\'none\';this.nextElementSibling.style.display=\'block\'">';
                html += '    <div class="placeholder-icon" style="display:none">&#9830;</div>';
            } else {
                html += '    <div class="placeholder-icon">&#9830;</div>';
            }
            html += '    <div class="placeholder-text">Preview</div>';
            html += '  </div>';
            html += '  <div class="style-card-body">';
            html += '    <div class="style-card-name">' + escapeHtml(s.name) + '</div>';
            html += '    <div class="style-card-desc">' + escapeHtml(s.desc || '') + '</div>';
            html += '    <button class="style-card-select" onclick="event.stopPropagation();window._creatorConfirmStyle(' + i + ')">';
            html += isSelected ? '&#10003; Selected' : 'Select &amp; Continue';
            html += '    </button>';
            html += '  </div>';
            html += '</div>';
        }

        carousel.innerHTML = html;

        // Dots
        var dots = '';
        for (var j = 0; j < tableStyles.length; j++) {
            dots += '<div class="carousel-dot' + (j === 0 ? ' active' : '') + '" data-idx="' + j + '" onclick="window._creatorScrollToStyle(' + j + ')"></div>';
        }
        dotsEl.innerHTML = dots;

        // Scroll observer for active dot
        var observer = new IntersectionObserver(function(entries) {
            entries.forEach(function(entry) {
                if (entry.isIntersecting) {
                    var idx = parseInt(entry.target.getAttribute('data-idx'));
                    var allDots = dotsEl.querySelectorAll('.carousel-dot');
                    allDots.forEach(function(d, di) {
                        d.classList.toggle('active', di === idx);
                    });
                }
            });
        }, { root: carousel, threshold: 0.6 });

        carousel.querySelectorAll('.style-card').forEach(function(card) {
            observer.observe(card);
        });
    }

    function scrollToStyle(idx) {
        var carousel = document.getElementById('style-carousel');
        var cards = carousel.querySelectorAll('.style-card');
        if (cards[idx]) {
            cards[idx].scrollIntoView({ behavior: 'smooth', block: 'nearest', inline: 'center' });
        }
    }

    // ── Table List ─────────────────────────────
    function renderTableList() {
        var container = document.getElementById('creator-table-list');
        var emptyMsg = document.getElementById('creator-empty');

        if (!savedTables || savedTables.length === 0) {
            container.innerHTML = '';
            emptyMsg.style.display = 'block';
            return;
        }

        emptyMsg.style.display = 'none';
        var html = '';

        for (var i = 0; i < savedTables.length; i++) {
            var t = savedTables[i];
            var settings = t.settings || {};
            var chairCount = (t.chairs || []).length;

            var isSpawned = t.spawned || false;
            var modeTag = isSpawned
                ? '<span class="creator-card-mode-tag tag-spawned">Spawned</span>'
                : '<span class="creator-card-mode-tag tag-existing">Existing</span>';

            html += '<div class="creator-table-card" data-id="' + t.id + '">';
            html += '  <div class="creator-card-header">';
            html += '    <span class="creator-card-name">' + escapeHtml(t.label || 'Unnamed') + modeTag + '</span>';
            html += '    <span class="creator-card-id">ID: ' + t.id + '</span>';
            html += '  </div>';
            html += '  <div class="creator-card-details">';
            var modeLabels = { auto: 'Auto', free: 'Free', money: 'Money', casino_chips: 'Casino' };
            var cm = settings.currencyMode || 'auto';

            html += '    <div class="creator-card-detail"><span class="label">Seats:</span><span class="value">' + chairCount + '</span></div>';
            html += '    <div class="creator-card-detail"><span class="label">Blinds:</span><span class="value">$' + (settings.smallBlind || 25) + '/$' + (settings.bigBlind || 50) + '</span></div>';
            html += '    <div class="creator-card-detail"><span class="label">Buy-in:</span><span class="value">$' + (settings.buyInMin || 500) + '-$' + (settings.buyInMax || 5000) + '</span></div>';
            html += '    <div class="creator-card-detail"><span class="label">Currency:</span><span class="value">' + (modeLabels[cm] || cm) + '</span></div>';
            html += '  </div>';
            html += '  <div class="creator-card-actions">';
            html += '    <button class="creator-card-btn edit" onclick="window._creatorEdit(' + t.id + ')">Edit</button>';
            html += '    <button class="creator-card-btn delete" onclick="window._creatorDelete(' + t.id + ')">Delete</button>';
            html += '  </div>';
            html += '</div>';
        }

        container.innerHTML = html;
    }

    // ── Form Reset ─────────────────────────────
    function resetForm(tableData) {
        if (tableData) {
            // Editing existing
            document.getElementById('creator-name').value = tableData.label || '';
            document.getElementById('creator-sb').value = (tableData.settings && tableData.settings.smallBlind) || 25;
            document.getElementById('creator-bb').value = (tableData.settings && tableData.settings.bigBlind) || 50;
            document.getElementById('creator-buyin-min-input').value = (tableData.settings && tableData.settings.buyInMin) || 500;
            document.getElementById('creator-buyin-max-input').value = (tableData.settings && tableData.settings.buyInMax) || 5000;
            document.getElementById('creator-rebuy').checked = tableData.settings ? tableData.settings.allowRebuy !== false : true;
            var _cmEl = document.getElementById('creator-currency-mode');
            var _bsEl = document.getElementById('creator-buyin-step');
            var _btEl = document.getElementById('creator-bet-step');
            if (_cmEl) _cmEl.value = (tableData.settings && tableData.settings.currencyMode) || 'auto';
            if (_bsEl) _bsEl.value = (tableData.settings && tableData.settings.buyInStep) || 500;
            if (_btEl) _btEl.value = (tableData.settings && tableData.settings.betStep) || 50;

            // Mark data
            tableMarked = true;
            tableMarkData = {
                coords: tableData.tableCoords,
                heading: tableData.tableHeading,
                model: tableData.tableModel,
            };
            chairsMarked = (tableData.chairs || []).map(function(c, idx) {
                return {
                    index: idx + 1,
                    coords: c.coords,
                    heading: c.heading,
                    model: c.model,
                };
            });

            // Tell Lua to populate marks
            creatorSend('creator:editTable', {
                id: tableData.id,
                tableCoords: tableData.tableCoords,
                tableHeading: tableData.tableHeading,
                tableModel: tableData.tableModel,
                chairs: tableData.chairs,
            });
        } else {
            // New table
            document.getElementById('creator-name').value = '';
            document.getElementById('creator-sb').value = 25;
            document.getElementById('creator-bb').value = 50;
            document.getElementById('creator-buyin-min-input').value = 500;
            document.getElementById('creator-buyin-max-input').value = 5000;
            document.getElementById('creator-rebuy').checked = true;
            var _cmEl2 = document.getElementById('creator-currency-mode');
            var _bsEl2 = document.getElementById('creator-buyin-step');
            var _btEl2 = document.getElementById('creator-bet-step');
            if (_cmEl2) _cmEl2.value = 'auto';
            if (_bsEl2) _bsEl2.value = 500;
            if (_btEl2) _btEl2.value = 50;

            tableMarked = false;
            tableMarkData = null;
            chairsMarked = [];

            creatorSend('creator:newTable', {
                mode: creatorMode || 'existing',
                styleId: selectedStyle ? selectedStyle.id : null,
            });
        }
    }

    // ── Form Render ────────────────────────────
    function renderForm() {
        var formTitle = document.getElementById('creator-form-title');
        formTitle.textContent = editingTable ? ('Edit: ' + (editingTable.label || 'Table')) : 'Configure Table';

        // Step indicator: 2-step for existing, 3-step for spawn, hidden for edit
        var stepInd = document.getElementById('creator-step-indicator');
        if (stepInd) {
            if (editingTable) {
                stepInd.style.display = 'none';
            } else if (creatorMode === 'existing') {
                stepInd.style.display = 'flex';
                stepInd.innerHTML =
                    '<div class="step done">&#10003;</div>' +
                    '<div class="step-line active"></div>' +
                    '<div class="step active">2</div>';
            } else {
                stepInd.style.display = 'flex';
                stepInd.innerHTML =
                    '<div class="step done">&#10003;</div>' +
                    '<div class="step-line active"></div>' +
                    '<div class="step done">&#10003;</div>' +
                    '<div class="step-line active"></div>' +
                    '<div class="step active">3</div>';
            }
        }

        // Mode badge
        var badgeEl = document.getElementById('creator-mode-badge');
        if (creatorMode) {
            badgeEl.style.display = '';
            if (creatorMode === 'spawn') {
                badgeEl.className = 'creator-mode-badge mode-spawn';
                badgeEl.textContent = 'Spawn Mode';
            } else {
                badgeEl.className = 'creator-mode-badge mode-existing';
                badgeEl.textContent = 'Existing Props';
            }
        } else {
            badgeEl.style.display = 'none';
        }

        // Style badge
        var styleBadge = document.getElementById('creator-style-badge');
        if (selectedStyle) {
            styleBadge.style.display = '';
            styleBadge.textContent = selectedStyle.name;
        } else {
            styleBadge.style.display = 'none';
        }

        // Dynamic labels based on mode
        var isSpawnMode = creatorMode === 'spawn';
        var placedWord = isSpawnMode ? 'Placed' : 'Marked';
        var markingWord = isSpawnMode ? 'Placing' : 'Marking';

        // ── Table Setup Card ────────────────────
        var tableCard = document.getElementById('setup-card-table');
        var tableIcon = tableCard.querySelector('.setup-card-icon');
        var tableStatus = document.getElementById('setup-card-table-status');
        var tableIsMarking = isMarking && markingTarget === 'table';

        tableCard.classList.remove('marking', 'complete', 'partial');

        if (tableIsMarking) {
            tableCard.classList.add('marking');
            tableIcon.innerHTML = '&#9679;';
            tableStatus.textContent = markingWord + '... (aim + E to confirm)';
        } else if (tableMarked && tableMarkData) {
            tableCard.classList.add('complete');
            tableIcon.innerHTML = '&#10003;';
            tableStatus.textContent = placedWord + ' \u2014 click to redo';
        } else {
            tableIcon.innerHTML = '&#9678;';
            tableStatus.textContent = isSpawnMode ? 'Click to place' : 'Click to mark';
        }

        // ── Chairs Setup Card ───────────────────
        var chairCard = document.getElementById('setup-card-chairs');
        var chairIcon = chairCard.querySelector('.setup-card-icon');
        var chairStatus = document.getElementById('setup-card-chairs-status');
        var chairDotsEl = document.getElementById('chair-dots');
        var chairDetails = document.getElementById('chair-details');
        var chairIsMarking = isMarking && markingTarget === 'chairs';
        var chairCount = chairsMarked.length;
        var chairsDone = chairCount >= 2;

        chairCard.classList.remove('marking', 'complete', 'partial');

        if (chairIsMarking) {
            chairCard.classList.add('marking');
            chairIcon.innerHTML = '&#9679;';
            chairStatus.textContent = markingWord + ' chair ' + (chairCount + 1) + '... (E to confirm, F to finish)';
        } else if (chairsDone) {
            chairCard.classList.add('complete');
            chairIcon.innerHTML = '&#10003;';
            chairStatus.textContent = chairCount + ' chair' + (chairCount !== 1 ? 's' : '') + ' \u2014 click to redo';
        } else if (chairCount > 0) {
            chairCard.classList.add('partial');
            chairIcon.innerHTML = '&#9906;';
            chairStatus.textContent = chairCount + ' / 2 minimum';
        } else {
            chairIcon.innerHTML = '&#9906;';
            chairStatus.textContent = '2\u20138 required';
        }

        // Chair dots (8 slots, filled based on count)
        var dotsHtml = '';
        for (var di = 0; di < 8; di++) {
            dotsHtml += '<div class="chair-dot' + (di < chairCount ? ' filled' : '') + '"></div>';
        }
        chairDotsEl.innerHTML = dotsHtml;

        // Chair details: show when any chairs marked
        chairDetails.style.display = chairCount > 0 ? 'block' : 'none';

        renderChairList();
        updateSaveButton();
    }

    function renderChairList() {
        var container = document.getElementById('creator-chair-list');
        if (!container) return;

        if (chairsMarked.length === 0) {
            container.innerHTML = '';
            updateSaveButton();
            return;
        }

        var html = '<div class="chair-list">';
        for (var i = 0; i < chairsMarked.length; i++) {
            var c = chairsMarked[i];
            var coordStr = c.coords[0].toFixed(1) + ', ' + c.coords[1].toFixed(1) + ', ' + c.coords[2].toFixed(1);
            html += '<div class="chair-item">';
            html += '  <span class="chair-item-label"><span>#' + (i + 1) + '</span></span>';
            html += '  <span class="chair-item-coords">' + coordStr + '</span>';
            html += '  <button class="chair-item-remove" onclick="event.stopPropagation();window._creatorRemoveChair(' + (i + 1) + ')" title="Remove">&times;</button>';
            html += '</div>';
        }
        html += '</div>';

        container.innerHTML = html;
        updateSaveButton();
    }

    function updateSaveButton() {
        var btn = document.getElementById('btn-creator-save');
        var name = document.getElementById('creator-name').value.trim();
        var canSave = tableMarked && chairsMarked.length >= 2 && name.length > 0;
        btn.disabled = !canSave;

        // Validation hints
        var hints = [];
        if (!name) hints.push('name');
        if (!tableMarked) hints.push('table position');
        if (chairsMarked.length < 2) hints.push(chairsMarked.length === 0 ? 'chairs' : '1 more chair');

        var hintEl = document.getElementById('creator-save-hint');
        if (hints.length > 0 && !canSave) {
            hintEl.textContent = 'Missing: ' + hints.join(', ');
            hintEl.style.display = 'block';
        } else {
            hintEl.style.display = 'none';
        }
    }

    // ── Actions ────────────────────────────────
    function startMarkTable() {
        isMarking = true;
        markingTarget = 'table';
        renderForm();
        creatorSend('creator:startMarkTable', { mode: creatorMode || 'existing' });
    }

    function startMarkChairs() {
        isMarking = true;
        markingTarget = 'chairs';
        chairsMarked = [];
        renderForm();
        creatorSend('creator:startMarkChairs', { mode: creatorMode || 'existing' });
    }

    function removeChair(index) {
        creatorSend('creator:removeChair', { index: index });
        chairsMarked.splice(index - 1, 1);
        renderForm();
    }

    function saveTable() {
        var name = document.getElementById('creator-name').value.trim();
        if (!name) { alert('Enter a table name.'); return; }
        if (!tableMarked) { alert('Mark a table position first.'); return; }
        if (chairsMarked.length < 2) { alert('Mark at least 2 chairs.'); return; }

        var sb = parseInt(document.getElementById('creator-sb').value) || 25;
        var bb = parseInt(document.getElementById('creator-bb').value) || 50;
        var buyMin = parseInt(document.getElementById('creator-buyin-min-input').value) || 500;
        var buyMax = parseInt(document.getElementById('creator-buyin-max-input').value) || 5000;
        var rebuy = document.getElementById('creator-rebuy').checked;

        if (bb <= sb) { alert('Big blind must be larger than small blind.'); return; }
        if (buyMax <= buyMin) { alert('Max buy-in must be larger than min buy-in.'); return; }
        if (buyMin < bb * 5) { alert('Min buy-in should be at least 5x the big blind ($' + (bb * 5) + ').'); return; }

        var saveBtn = document.getElementById('btn-creator-save');
        saveBtn.disabled = true;
        saveBtn.innerHTML = '<span class="save-icon">&#9830;</span> Saving...';

        setTimeout(function() {
            saveBtn.disabled = false;
            saveBtn.innerHTML = '<span class="save-icon">&#9830;</span> Save Table';
        }, 5000);

        var currModeEl = document.getElementById('creator-currency-mode');
        var buyStepEl = document.getElementById('creator-buyin-step');
        var betStepEl = document.getElementById('creator-bet-step');

        creatorSend('creator:save', {
            label: name,
            smallBlind: sb,
            bigBlind: bb,
            buyInMin: buyMin,
            buyInMax: buyMax,
            allowRebuy: rebuy,
            currencyMode: currModeEl ? currModeEl.value || 'auto' : 'auto',
            buyInStep: buyStepEl ? parseInt(buyStepEl.value) || 0 : 0,
            betStep: betStepEl ? parseInt(betStepEl.value) || 0 : 0,
            spawned: creatorMode === 'spawn',
            styleId: selectedStyle ? selectedStyle.id : null,
        });
    }

    function editTable(id) {
        var tbl = null;
        for (var i = 0; i < savedTables.length; i++) {
            if (savedTables[i].id === id) {
                tbl = savedTables[i];
                break;
            }
        }
        if (!tbl) return;
        creatorMode = tbl.spawned ? 'spawn' : 'existing';
        switchToCreate(tbl);
    }

    function deleteTable(id) {
        var tbl = null;
        for (var i = 0; i < savedTables.length; i++) {
            if (savedTables[i].id === id) {
                tbl = savedTables[i];
                break;
            }
        }
        if (!tbl) return;

        showConfirmDialog(
            'Delete Table',
            'Delete "' + escapeHtml(tbl.label || 'Unnamed') + '" (ID: ' + id + ')? This cannot be undone.',
            function() {
                creatorSend('creator:delete', { id: id });
            }
        );
    }

    // ── Confirm Dialog ─────────────────────────
    function showConfirmDialog(title, message, onConfirm) {
        confirmCallback = onConfirm;
        var overlay = document.getElementById('creator-confirm');
        overlay.style.display = 'flex';
        document.getElementById('creator-confirm-title').textContent = title;
        document.getElementById('creator-confirm-msg').textContent = message;
    }

    function closeConfirmDialog() {
        confirmCallback = null;
        document.getElementById('creator-confirm').style.display = 'none';
    }

    function confirmYes() {
        if (confirmCallback) confirmCallback();
        closeConfirmDialog();
    }

    // ── Utility ────────────────────────────────
    function escapeHtml(str) {
        var d = document.createElement('div');
        d.textContent = str || '';
        return d.innerHTML;
    }

    // ── Global bindings ────────────────────────
    window._creatorEdit = editTable;
    window._creatorDelete = deleteTable;
    window._creatorRemoveChair = removeChair;
    window._creatorClose = function() { hideCreator(); creatorSend('creator:close', {}); };
    window._creatorSwitchTab = function(tab) {
        if (tab === 'list') switchToList();
        else if (tab === 'create') switchToModeSelect();
    };
    window._creatorSelectMode = selectMode;
    window._creatorBackToMode = function() { switchToModeSelect(); };
    window._creatorSelectStyle = selectStyle;
    window._creatorConfirmStyle = function(idx) {
        selectStyle(idx);
        confirmStyle();
    };
    window._creatorScrollToStyle = scrollToStyle;
    window._creatorStartMarkTable = startMarkTable;
    window._creatorStartMarkChairs = startMarkChairs;
    window._creatorSave = saveTable;
    window._creatorCancelCreate = function() {
        if (editingTable) {
            switchToList();
        } else if (creatorMode === 'spawn') {
            switchToStyleSelect();
        } else {
            switchToModeSelect();
        }
    };
    window._creatorConfirmYes = confirmYes;
    window._creatorConfirmNo = closeConfirmDialog;

    // Live validation on name input
    document.addEventListener('DOMContentLoaded', function() {
        var nameInput = document.getElementById('creator-name');
        if (nameInput) {
            nameInput.addEventListener('input', updateSaveButton);
        }
    });
})();

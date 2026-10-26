/* ============================================
   Player Profile Card — NUI Logic
   ============================================ */

(function () {
    'use strict';

    const overlay = document.getElementById('profile-overlay');
    if (!overlay) return;

    // ── Format helpers ──────────────────────────

    function formatNumber(n) {
        if (n == null) return '0';
        if (Math.abs(n) >= 1000000) return (n / 1000000).toFixed(1) + 'M';
        if (Math.abs(n) >= 1000) return (n / 1000).toFixed(1) + 'K';
        return n.toLocaleString();
    }

    function formatMoney(n) {
        if (n == null) return '$0';
        const prefix = n >= 0 ? '+$' : '-$';
        return prefix + formatNumber(Math.abs(n));
    }

    function formatDate(timestamp) {
        if (!timestamp) return '--';
        const d = new Date(timestamp * 1000);
        return d.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });
    }

    // Rank tier → icon
    function rankIcon(tierName) {
        const icons = {
            'Fresh Deck':     '🃏',
            'Penny Ante':     '🥉',
            'Table Regular':  '🥈',
            'Card Sharp':     '🥇',
            'High Roller':    '💎',
            'Shark':          '🦈',
        };
        return icons[tierName] || '🃏';
    }

    // ── Render profile card ─────────────────────

    function renderProfile(data, isOwn) {
        const profitClass = data.netProfit >= 0 ? 'positive' : 'negative';

        overlay.innerHTML = `
            <div class="profile-card">
                <div class="profile-banner">
                    <div class="profile-rank-badge" style="border-color: ${data.rankColor || '#888'}; color: ${data.rankColor || '#888'}">
                        ${rankIcon(data.rankTier)}
                    </div>
                    <div class="profile-name-block">
                        <div class="profile-name">${escapeHtml(data.name || 'Unknown')}</div>
                        ${data.title ? `<div class="profile-title">${escapeHtml(data.title)}</div>` : ''}
                        <div class="profile-rank-tier" style="color: ${data.rankColor || '#888'}">${escapeHtml(data.rankTier || 'Unranked')}</div>
                    </div>
                    <button class="profile-close" onclick="window._profileClose()">&times;</button>
                </div>

                <div class="profile-playstyle">
                    <span class="playstyle-label">Play Style</span>
                    <span class="playstyle-value">${escapeHtml(data.playStyle || 'Unknown')}</span>
                </div>

                <div class="profile-stats">
                    <div class="stat-item">
                        <span class="stat-label">Hands Played</span>
                        <span class="stat-value">${formatNumber(data.handsPlayed)}</span>
                    </div>
                    <div class="stat-item">
                        <span class="stat-label">Win Rate</span>
                        <span class="stat-value gold">${data.winRate}%</span>
                    </div>
                    <div class="stat-item">
                        <span class="stat-label">Showdown Wins</span>
                        <span class="stat-value">${formatNumber(data.showdownWins)}</span>
                    </div>
                    <div class="stat-item">
                        <span class="stat-label">Showdown Win%</span>
                        <span class="stat-value">${data.showdownWinRate}%</span>
                    </div>
                    <div class="stat-item">
                        <span class="stat-label">Biggest Pot</span>
                        <span class="stat-value gold">$${formatNumber(data.biggestPot)}</span>
                    </div>
                    <div class="stat-item">
                        <span class="stat-label">Net Profit</span>
                        <span class="stat-value ${profitClass}">${formatMoney(data.netProfit)}</span>
                    </div>
                </div>

                <div class="profile-divider"></div>

                <div class="profile-streaks">
                    <div class="streak-item">
                        <div class="streak-value">${data.currentStreak || 0}</div>
                        <div class="streak-label">Current Streak</div>
                    </div>
                    <div class="streak-item">
                        <div class="streak-value">${data.bestStreak || 0}</div>
                        <div class="streak-label">Best Streak</div>
                    </div>
                    <div class="streak-item">
                        <div class="streak-value">${data.sessionsPlayed || 0}</div>
                        <div class="streak-label">Sessions</div>
                    </div>
                </div>

                <div class="profile-footer">
                    <span class="profile-meta">Member since ${formatDate(data.firstPlayed)}</span>
                    <span class="profile-meta">Last played ${formatDate(data.lastPlayed)}</span>
                </div>
            </div>
        `;

        overlay.style.display = 'flex';
    }

    function escapeHtml(str) {
        if (!str) return '';
        return String(str)
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;');
    }

    // ── Show / Hide ─────────────────────────────

    function showProfile(data, isOwn) {
        renderProfile(data, isOwn);
    }

    function hideProfile() {
        overlay.style.display = 'none';
        overlay.innerHTML = '';
        fetch(`https://${GetParentResourceName()}/profile:closed`, {
            method: 'POST', body: JSON.stringify({})
        }).catch(function() {});
    }

    // Close on click outside card
    overlay.addEventListener('click', function (e) {
        if (e.target === overlay) hideProfile();
    });

    // Close on Escape
    document.addEventListener('keydown', function (e) {
        if (e.key === 'Escape' && overlay.style.display === 'flex') {
            hideProfile();
        }
    });

    // Global close handler
    window._profileClose = hideProfile;

    // ── NUI message listener ────────────────────

    window.addEventListener('message', function (e) {
        const msg = e.data;
        if (!msg || !msg.action) return;
        if (msg.action.indexOf('profile:') !== 0) return;

        if (msg.action === 'profile:show') {
            showProfile(msg.data, msg.isOwn);
        } else if (msg.action === 'profile:hide') {
            hideProfile();
        }
    });
})();


let currentPosition = 0; // Position in Prozent (0 = geschlossen, 100 = offen)
let isMoving = false;

// ===== EVENT LISTENER - Nimmt Daten von der Spiel-Logik entgegen =====
window.addEventListener("message", function(event) {
    if (event.data.action === "toggle") {
        if (event.data.show) {
            document.getElementById("screen").classList.remove("d-none");
            addEntranceEffects();
        } else {
            document.getElementById("screen").classList.add("d-none");
        }

        document.getElementById("objectName").textContent = event.data.name;
        document.getElementById("toggleButton").setAttribute("data-position", JSON.stringify(event.data.position));
        document.getElementById("toggleButton2").setAttribute("data-position", JSON.stringify(event.data.position));
    }
});

// ===== BUTTON: ÖFFNEN - JETZT MIT EINDEUTIGEM BEFEHL =====
document.getElementById("toggleButton").addEventListener("click", function() {
    if (isMoving) return;
    
    let objectName = document.getElementById("objectName").textContent;
    let position = document.getElementById("toggleButton").getAttribute("data-position");

    if (!position) {
        console.error("Keine gültige Position für Toggle-Event!");
        return;
    }

    addButtonPressEffect(this);

    // NEU: Wir senden einen eindeutigen Status 'open' an den Server
    fetch(`https://${GetParentResourceName()}/setRolloState`, { // Endpunkt geändert
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ 
            position: JSON.parse(position), 
            name: objectName,
            state: 'open' // Eindeutiger Befehl
        })
    }).catch(error => console.error("Fehler beim Senden an den Server:", error));
    
    moveRollo('up');
});

// ===== BUTTON: SCHLIESSEN - JETZT MIT EINDEUTIGEM BEFEHL =====
document.getElementById("toggleButton2").addEventListener("click", function() {
    if (isMoving) return;
    
    let objectName = document.getElementById("objectName").textContent;
    let position = document.getElementById("toggleButton2").getAttribute("data-position");

    if (!position) {
        console.error("Keine gültige Position für Toggle-Event!");
        return;
    }

    addButtonPressEffect(this);

    // NEU: Wir senden einen eindeutigen Status 'close' an den Server
    fetch(`https://${GetParentResourceName()}/setRolloState`, { // Endpunkt geändert
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ 
            position: JSON.parse(position), 
            name: objectName,
            state: 'close' // Eindeutiger Befehl
        })
    }).catch(error => console.error("Fehler beim Senden an den Server:", error));
    
    moveRollo('down');
});

// ===== BUTTON: UI SCHLIESSEN (X) =====
document.getElementById("closeButton").addEventListener("click", function() {
    addExitEffects();
    fetch(`https://${GetParentResourceName()}/closeUI`, { method: "POST", body: "{}" });
});

// ===== VISUELLE STEUERUNGSFUNKTIONEN =====

function moveRollo(direction) {
    if (isMoving) return;
    isMoving = true;
    updateStatus('MOVING...', false);
    const buttons = document.querySelectorAll('.control-btn');
    buttons.forEach(btn => btn.classList.add('loading'));
    const rolloBlinds = document.getElementById('rolloBlinds');
    if (direction === 'up') {
        currentPosition = 100;
        rolloBlinds.classList.add('open');
        rolloBlinds.classList.remove('closed');
        addRolloEffect('opening');
    } else {
        currentPosition = 0;
        rolloBlinds.classList.add('closed');
        rolloBlinds.classList.remove('open');
        addRolloEffect('closing');
    }
    updatePositionIndicator();
    setTimeout(() => {
        isMoving = false;
        updateStatus('READY', true);
        buttons.forEach(btn => btn.classList.remove('loading'));
        addCompletionEffect();
    }, 1200);
}

function updatePositionIndicator() {
    const thumb = document.getElementById('positionThumb');
    const fill = document.getElementById('positionFill');
    const label = document.getElementById('positionLabel');
    if (thumb && fill && label) {
        requestAnimationFrame(() => {
            thumb.style.left = `${currentPosition}%`;
            fill.style.width = `${currentPosition}%`;
            label.textContent = `${currentPosition}%`;
        });
    }
}

function updateStatus(text, active) {
    const statusText = document.querySelector('.status-text');
    const statusDot = document.querySelector('.status-dot');
    if (statusText) {
        statusText.style.opacity = '0';
        setTimeout(() => {
            statusText.textContent = text;
            statusText.style.opacity = '1';
        }, 150);
    }
    if (statusDot) {
        if (active) {
            statusDot.style.background = 'linear-gradient(135deg, #10b981, #059669)';
            statusDot.style.boxShadow = '0 0 16px rgba(16, 185, 129, 0.6)';
        } else {
            statusDot.style.background = 'linear-gradient(135deg, #f59e0b, #d97706)';
            statusDot.style.boxShadow = '0 0 16px rgba(245, 158, 11, 0.6)';
        }
    }
}

// ===== ZUSÄTZLICHE VISUELLE EFFEKTE =====

function addEntranceEffects() {
    const elements = document.querySelectorAll('.control-btn, .position-indicator, .status-display');
    elements.forEach((el, index) => {
        el.style.opacity = '0';
        el.style.transform = 'translateY(20px)';
        setTimeout(() => {
            el.style.transition = 'all 0.4s cubic-bezier(0.4, 0, 0.2, 1)';
            el.style.opacity = '1';
            el.style.transform = 'translateY(0)';
        }, 150 + (index * 100));
    });
}

function addExitEffects() {
    document.getElementById("screen").classList.add("d-none");
}

function addButtonPressEffect(button) {
    const ripple = document.createElement('div');
    ripple.style.cssText = `
        position: absolute; border-radius: 50%;
        background: rgba(255, 255, 255, 0.4);
        transform: scale(0);
        animation: rippleEffect 0.6s linear;
        pointer-events: none;
        left: 50%; top: 50%;
        width: 150px; height: 150px;
        margin-left: -75px; margin-top: -75px;
    `;
    button.appendChild(ripple);
    const styleSheet = document.styleSheets[0];
    try {
        styleSheet.insertRule(`@keyframes rippleEffect { to { transform: scale(2); opacity: 0; } }`, styleSheet.cssRules.length);
    } catch (e) {}
    setTimeout(() => ripple.remove(), 600);
}

function addRolloEffect() {
    const frame = document.querySelector('.window-frame');
    if (!frame) return;
    const styleSheet = document.styleSheets[0];
    try {
        styleSheet.insertRule(`@keyframes frameShake { 0%, 100% { transform: translateX(0); } 20%, 60% { transform: translateX(-2px); } 40%, 80% { transform: translateX(2px); } }`, styleSheet.cssRules.length);
    } catch (e) {}
    frame.style.animation = 'frameShake 0.5s ease-in-out';
    setTimeout(() => { frame.style.animation = ''; }, 500);
}

function addCompletionEffect() {
    const statusDot = document.querySelector('.status-dot');
    if (statusDot) {
        const styleSheet = document.styleSheets[0];
        try {
            styleSheet.insertRule(`@keyframes completionPulse { 0% { transform: scale(1); } 50% { transform: scale(1.3); } 100% { transform: scale(1); } }`, styleSheet.cssRules.length);
        } catch (e) {}
        statusDot.style.animation = 'completionPulse 0.4s ease-out';
        setTimeout(() => { statusDot.style.animation = ''; }, 400);
    }
}

// ===== TASTATURSTEUERUNG =====
document.addEventListener('keydown', function(event) {
    if (document.getElementById("screen").classList.contains("d-none")) return;
    switch(event.key) {
        case 'ArrowUp': case 'w': case 'W':
            event.preventDefault();
            document.getElementById("toggleButton").click();
            break;
        case 'ArrowDown': case 's': case 'S':
            event.preventDefault();
            document.getElementById("toggleButton2").click();
            break;
        case 'Escape':
            event.preventDefault();
            document.getElementById("closeButton").click();
            break;
    }
});

// ===== INITIALISIERUNG =====
document.addEventListener('DOMContentLoaded', function() {
    updatePositionIndicator();
    updateStatus('READY', true);
});

// ===== FALLBACK-FUNKTION =====
if (typeof GetParentResourceName === 'undefined') {
    window.GetParentResourceName = () => 'mein-script-name';
}
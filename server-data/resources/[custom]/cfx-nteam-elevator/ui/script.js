const menu = document.getElementById('elevator-menu');
const prompt = document.getElementById('interaction-prompt');
const destinations = document.getElementById('destinations');
const status = document.getElementById('status');
const closeButton = document.getElementById('close-menu');
let submitting = false;

async function request(action, data = {}) {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 8000);
    try {
        const response = await fetch(`https://${GetParentResourceName()}/${action}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json; charset=UTF-8' },
            body: JSON.stringify(data),
            signal: controller.signal
        });
        if (!response.ok) throw new Error('Unable to reach the elevator. Please try again.');
        const result = await response.json();
        if (!result.ok) throw new Error(result.error || 'Unable to use the elevator.');
        return result;
    } catch (error) {
        if (error.name === 'AbortError') throw new Error('The elevator did not respond. Please try again.');
        throw error;
    } finally {
        clearTimeout(timeout);
    }
}

function hideMenu() {
    menu.hidden = true;
    if (menu.contains(document.activeElement)) document.activeElement.blur();
}

async function closeMenu() {
    try {
        await request('close');
        hideMenu();
    } catch (error) {
        status.textContent = error.message;
    }
}

async function travel(stop) {
    if (submitting) return;
    submitting = true;
    status.textContent = '';
    destinations.querySelectorAll('button').forEach(button => { button.disabled = true; });
    try {
        await request('travel', { stop });
        hideMenu();
    } catch (error) {
        status.textContent = error.message;
    } finally {
        submitting = false;
        destinations.querySelectorAll('button').forEach(button => { button.disabled = button.classList.contains('current'); });
    }
}

function renderMenu(data) {
    submitting = false;
    status.textContent = '';
    prompt.hidden = true;
    document.getElementById('brand').textContent = data.brand;
    document.getElementById('menu-title').textContent = data.title;
    document.getElementById('current-location').textContent = data.current;
    const icon = ['home', 'building', 'spa'].includes(data.icon) ? data.icon : 'building';
    document.getElementById('group-icon').setAttribute('href', `#icon-${icon}`);
    destinations.replaceChildren();
    for (const stop of data.stops) {
        const button = document.createElement('button');
        button.type = 'button';
        button.className = `destination${stop.current ? ' current' : ''}`;
        button.disabled = Boolean(stop.current);
        if (stop.current) button.setAttribute('aria-current', 'location');
        const badge = document.createElement('span');
        badge.className = 'key-bind';
        badge.textContent = stop.badge;
        badge.setAttribute('aria-hidden', 'true');
        const label = document.createElement('span');
        label.className = 'destination-name';
        label.textContent = stop.label;
        const suffix = document.createElement('span');
        suffix.className = stop.current ? 'current-tag' : 'destination-arrow';
        suffix.textContent = stop.current ? 'Current' : '\u203a';
        if (!stop.current) suffix.setAttribute('aria-hidden', 'true');
        button.append(badge, label, suffix);
        button.addEventListener('click', () => travel(stop.id));
        destinations.append(button);
    }
    menu.hidden = false;
    (destinations.querySelector('button:not(:disabled)') || closeButton).focus();
}

window.addEventListener('message', ({ data }) => {
    if (!data || typeof data !== 'object') return;
    if (data.type === 'open') renderMenu(data);
    if (data.type === 'close') hideMenu();
    if (data.type === 'prompt') {
        prompt.hidden = !data.show || !menu.hidden;
        if (data.show) {
            document.getElementById('interaction-key').textContent = data.key;
            document.getElementById('interaction-label').textContent = data.label;
        }
    }
});

closeButton.addEventListener('click', closeMenu);
document.addEventListener('contextmenu', event => event.preventDefault());
document.addEventListener('keydown', event => {
    if (menu.hidden) return;
    if (event.key === 'Escape') {
        event.preventDefault();
        if (!event.repeat) closeMenu();
    }
    if (event.key === 'Tab') {
        const controls = [...menu.querySelectorAll('button:not(:disabled)')];
        const first = controls[0];
        const last = controls[controls.length - 1];
        if (event.shiftKey && document.activeElement === first) {
            event.preventDefault();
            last.focus();
        } else if (!event.shiftKey && document.activeElement === last) {
            event.preventDefault();
            first.focus();
        }
    }
});
request('ready').catch(error => console.error(error.message));

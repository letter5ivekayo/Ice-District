(() => {
    const $ = (id) => document.getElementById(id);

    const root = $('root');
    const canvas = $('tracker-canvas');
    const ctx = canvas.getContext('2d');

    const COLOR_TARGET = '#ff4d5e';
    const COLOR_BLOCKED = '#ffb938';
    const MONTHS = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];

    let visible = false;
    let lastUpdate = 0;
    let accent = '#4da3ff';
    let bg = null;
    let camOn = false;
    let recStart = null;

    function setVisible(v) {
        if (visible === v) return;
        visible = v;
        root.classList.toggle('visible', v);
        if (!v) lastDrawKey = '';
    }

    function setText(el, value) {
        if (el && el.textContent !== value) el.textContent = value;
    }

    const pad = (n) => String(n).padStart(2, '0');

    // ------------------------------------------------------------ recording timecode + timestamp

    function tickClock() {
        const now = new Date();
        setText($('stamp-date'), pad(now.getDate()) + ' ' + MONTHS[now.getMonth()] + ' ' + now.getFullYear());
        setText($('stamp-time'), pad(now.getHours()) + ':' + pad(now.getMinutes()) + ':' + pad(now.getSeconds()));

        if (camOn && recStart !== null) {
            const s = Math.floor((performance.now() - recStart) / 1000);
            setText($('rec-time'), pad(Math.floor(s / 3600)) + ':' + pad(Math.floor((s % 3600) / 60)) + ':' + pad(s % 60));
        } else {
            setText($('rec-time'), '--:--:--');
        }
    }

    // ------------------------------------------------------------ nearby vehicles (ahead / behind)

    function setGap(id, data) {
        const el = $('gap-' + id);
        const clear = !data;
        el.classList.toggle('clear', clear);
        el.dataset.tier = clear ? 'none' : data.tier;
        if (clear) return;

        const hasTime = data.time !== undefined && data.time !== null;
        setText(el.querySelector('.time .num'), hasTime ? data.time.toFixed(2) : '--');
        setText(el.querySelector('.time .unit'), hasTime ? 's' : '');
        setText(el.querySelector('.dist .num'), String(data.dist));
        setText(el.querySelector('.dist .unit'), data.unit);

        const fill = el.querySelector('.fill');
        if (fill) {
            const w = Math.round((data.pct || 0) * 100) + '%';
            if (fill.dataset.w !== w) { fill.dataset.w = w; fill.style.width = w; }
        }
    }

    // ------------------------------------------------------------ locked vehicle (bottom center)

    function setLock(t) {
        const el = $('lock');
        el.classList.toggle('show', !!t);
        if (!t) return;

        el.dataset.tier = t.visible ? t.tier : 'none';
        el.classList.toggle('blocked', !t.visible);

        const hasTime = t.time !== undefined && t.time !== null;
        setText(el.querySelector('.time .num'), hasTime ? t.time.toFixed(2) : '--');
        setText(el.querySelector('.time .unit'), hasTime ? 's' : '');
        setText(el.querySelector('.dist .num'), String(t.dist));
        setText(el.querySelector('.dist .unit'), t.unit);

        setText($('lock-label'), 'Lock · ' + (t.ahead ? 'Ahead' : 'Behind') + (t.visible ? '' : ' · Blocked'));

        const trend = $('lock-trend');
        const trendClass = 'trend ' + (t.closing ? 'closing' : 'opening');
        if (trend.className !== trendClass) trend.className = trendClass;
        setText(trend, (t.closing ? '▲ Closing ' : '▼ Opening ') + t.closingVal + ' ' + t.closingUnit);
    }

    // ------------------------------------------------------------ REC state, view label, speed, zoom

    function setStatus(info) {
        camOn = !!info.cam;
        if (camOn && recStart === null) recStart = performance.now();
        if (!camOn) recStart = null;

        setText($('rec-state'), camOn ? 'REC' : 'STBY');
        $('rec-dot').classList.toggle('standby', !camOn);

        let view = info.facing === 'rear' ? 'Rear view' : 'Front view';
        if (info.free) view += ' · Free look';
        setText($('view-label'), camOn ? view : 'Standby');

        setText($('speed'), info.speed + ' ' + info.speedUnit);

        const zoom = $('zoom');
        zoom.classList.toggle('off', !camOn);
        setText($('zoom-val'), info.zoom
            ? (info.zoom.dir === 'in' ? 'IN ' : 'OUT ') + info.zoom.val + ' ' + info.zoom.unit
            : 'NORMAL');
    }

    // ------------------------------------------------------------ tracker (radar)

    function rrect(x, y, w, h, r) {
        ctx.beginPath();
        ctx.moveTo(x + r, y);
        ctx.arcTo(x + w, y, x + w, y + h, r);
        ctx.arcTo(x + w, y + h, x, y + h, r);
        ctx.arcTo(x, y + h, x, y, r);
        ctx.arcTo(x, y, x + w, y, r);
        ctx.closePath();
    }

    // Car drawn pointing "up" at angle 0; the white strip marks the front
    function drawCar(x, y, angle, lenPx, widPx, color) {
        ctx.save();
        ctx.translate(x, y);
        ctx.rotate(angle);
        ctx.shadowColor = color;
        ctx.shadowBlur = 8;
        ctx.fillStyle = color;
        rrect(-widPx / 2, -lenPx / 2, widPx, lenPx, widPx * 0.35);
        ctx.fill();
        ctx.shadowBlur = 0;
        ctx.fillStyle = 'rgba(255, 255, 255, 0.92)';
        rrect(-widPx * 0.32, -lenPx / 2 + lenPx * 0.08, widPx * 0.64, lenPx * 0.18, widPx * 0.15);
        ctx.fill();
        ctx.restore();
    }

    let lastDrawKey = '';

    function drawTracker(t, blocked) {
        // Skip the redraw when nothing visible changed (values rounded to what a pixel can show)
        const key = [t.l.toFixed(1), t.f.toFixed(1), t.rh.toFixed(0), t.myLen.toFixed(1), t.tLen.toFixed(1),
            t.range, t.rangeLabel, blocked ? 1 : 0, accent].join('|');
        if (key === lastDrawKey) return;
        lastDrawKey = key;

        const W = canvas.width;
        const H = canvas.height;
        const cx = W / 2;
        const cy = H / 2;
        const radius = W / 2 - 2;
        const scale = radius / t.range;

        ctx.clearRect(0, 0, W, H);

        // range rings
        ctx.lineWidth = 1.5;
        [1 / 3, 2 / 3, 1].forEach((k) => {
            ctx.beginPath();
            ctx.arc(cx, cy, radius * k, 0, Math.PI * 2);
            ctx.strokeStyle = k === 1 ? 'rgba(255, 255, 255, 0.20)' : 'rgba(255, 255, 255, 0.08)';
            ctx.stroke();
        });

        // crosshair
        ctx.strokeStyle = 'rgba(255, 255, 255, 0.07)';
        ctx.beginPath();
        ctx.moveTo(cx, 0);
        ctx.lineTo(cx, H);
        ctx.moveTo(0, cy);
        ctx.lineTo(W, cy);
        ctx.stroke();

        // range label
        ctx.fillStyle = 'rgba(255, 255, 255, 0.45)';
        ctx.font = '600 15px "Segoe UI", Arial, sans-serif';
        ctx.textAlign = 'center';
        ctx.fillText(t.rangeLabel, cx, 22);

        // locked car position relative to me (l = right, f = forward)
        let x = t.l * scale;
        let y = -t.f * scale;
        const maxR = radius * 0.9;
        const dist = Math.hypot(x, y);
        const offscreen = dist > maxR;
        if (offscreen) {
            x *= maxR / dist;
            y *= maxR / dist;
        }

        const color = blocked ? COLOR_BLOCKED : COLOR_TARGET;

        // dashed line from me to target
        ctx.setLineDash([5, 6]);
        ctx.strokeStyle = color;
        ctx.globalAlpha = 0.5;
        ctx.lineWidth = 1.5;
        ctx.beginPath();
        ctx.moveTo(cx, cy);
        ctx.lineTo(cx + x, cy + y);
        ctx.stroke();
        ctx.setLineDash([]);
        ctx.globalAlpha = 1;

        // my car (center, pointing up)
        const myW = Math.max(2.0 * scale, 11);
        const myL = Math.max(t.myLen * scale, myW * 2.1);
        drawCar(cx, cy, 0, myL, myW, accent);

        // locked car
        if (offscreen) {
            ctx.beginPath();
            ctx.arc(cx + x, cy + y, 8, 0, Math.PI * 2);
            ctx.fillStyle = color;
            ctx.shadowColor = color;
            ctx.shadowBlur = 8;
            ctx.fill();
            ctx.shadowBlur = 0;
        } else {
            const tW = Math.max(2.0 * scale, 11);
            const tL = Math.max(t.tLen * scale, tW * 2.1);
            drawCar(cx + x, cy + y, (-t.rh * Math.PI) / 180, tL, tW, color);
        }
    }

    function setTracker(tracker, target) {
        const el = $('tracker');
        el.classList.toggle('show', !!tracker);
        if (!tracker || !target) return;

        const blocked = !target.visible;
        drawTracker(tracker, blocked);

        const state = $('tracker-state');
        state.classList.toggle('blocked', blocked);
        setText(state, blocked ? 'Blocked' : 'Live');

        const hasTime = target.time !== undefined && target.time !== null;
        setText($('foot-time'), hasTime ? target.time.toFixed(2) : '--');
        setText($('foot-time-unit'), hasTime ? 's' : '');
        setText($('foot-dist'), target.dist + ' ' + target.unit);
    }

    // ------------------------------------------------------------ toasts

    function toast(text) {
        const box = $('toasts');
        const el = document.createElement('div');
        el.className = 'toast';
        el.textContent = String(text).replace(/^Gap cam:\s*/i, '');
        box.appendChild(el);
        setTimeout(() => el.remove(), 3000);
        while (box.children.length > 3) box.firstChild.remove();
    }

    // ------------------------------------------------------------ messages from the game

    function update(d) {
        if (d.accent && d.accent !== accent) {
            accent = d.accent;
            document.documentElement.style.setProperty('--accent', accent);
        }

        // Config.HudBackgroundOpacity drives how dark the top/bottom fades and the radar/toast backing are
        if (typeof d.bg === 'number' && d.bg !== bg) {
            bg = d.bg;
            const docStyle = document.documentElement.style;
            docStyle.setProperty('--glass', 'rgba(0, 0, 0, ' + bg + ')');
            docStyle.setProperty('--scrim', 'rgba(0, 0, 0, ' + Math.min(0.9, bg * 1.1) + ')');
            docStyle.setProperty('--radar-bg', 'rgba(0, 0, 0, ' + Math.min(1, bg + 0.1) + ')');
        }

        lastUpdate = performance.now();
        setVisible(true);

        setStatus(d.info);
        setGap('ahead', d.ahead);
        setGap('behind', d.behind);
        setLock(d.target);
        setTracker(d.tracker, d.target);
    }

    // Updates can arrive faster than the screen refreshes: keep only the newest and render it once per frame
    let pending = null;
    let rafId = 0;
    let lastClock = 0;

    function flush() {
        rafId = 0;
        const d = pending;
        pending = null;
        if (!d) return;
        update(d);
        const now = performance.now();
        if (now - lastClock >= 250) {
            lastClock = now;
            tickClock();
        }
    }

    window.addEventListener('message', (event) => {
        const d = event.data;
        if (!d || !d.type) return;

        if (d.type === 'update') {
            pending = d;
            if (!rafId) rafId = requestAnimationFrame(flush);
        } else if (d.type === 'hide') {
            pending = null;
            setVisible(false);
        } else if (d.type === 'toast') {
            toast(d.text);
        }
    });

    // Let the game script know the overlay page loaded (it prints this in the F8 console)
    try {
        fetch('https://' + GetParentResourceName() + '/ready', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: '{}',
        });
    } catch (e) { /* ignore */ }

    // (the timecode and timestamp are refreshed from flush() while the HUD is visible, no idle timer needed)
    tickClock();

    // If updates stop (resource stopped, left the car, etc.) fade the HUD out
    setInterval(() => {
        if (visible && performance.now() - lastUpdate > 700) setVisible(false);
    }, 300);
})();

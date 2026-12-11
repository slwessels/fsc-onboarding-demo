// Layout audit of the live public site at phone, tablet and desktop widths. Headless Chrome, as a guest, made-up data.
//   node scripts/smoke/layout-audit.mjs                 # home, invest, open account (every screen) at 390, 768 and 1440
//   node scripts/smoke/layout-audit.mjs --width 390     # one width
//   node scripts/smoke/layout-audit.mjs --pages home,invest   # no records are written for these
// Walking every open-account screen saves one made-up application per width (email zzdemo.<run>.layout<width>@example.com).
// They are removed at the end with scripts/apex/reset-demo.apex. Prints one line per finding; exits 1 if any finding is left.
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { Browser, closeAll } from './browser.mjs';
import { applicant, newRunId, sanitise } from './lib.mjs';
import { cleanUp, left } from './org.mjs';

const BASE_URL = (process.env.BASE_URL || 'https://test9.my.site.com/coinit').replace(/\/$/, '');
const WIDTHS = [390, 768, 1440];
const FILE_INPUT = 'input.file-input:not([capture])';
const args = process.argv.slice(2);
const option = (name) => (args.includes(name) ? args[args.indexOf(name) + 1] : undefined);
const widths = option('--width') ? [Number(option('--width'))] : WIDTHS;
const pages = (option('--pages') || 'home,invest,open-account').split(',');

// Runs in the page. Returns a list of findings for what is on screen now.
const AUDIT = `
const out = [];
const vw = document.documentElement.clientWidth;
const visible = (el) => {
    const r = el.getBoundingClientRect();
    const s = getComputedStyle(el);
    return r.width > 0 && r.height > 0 && s.visibility !== 'hidden' && s.display !== 'none' && s.opacity !== '0';
};
const name = (el) => {
    const t = clean(el).slice(0, 40);
    return el.tagName.toLowerCase() + (el.getAttribute('name') ? '[name=' + el.getAttribute('name') + ']' : '') + (el.className && typeof el.className === 'string' ? '.' + el.className.trim().split(/\\s+/).join('.') : '') + (t ? ' "' + t + '"' : '');
};
const parent = (el) => el.parentElement || (el.getRootNode() instanceof ShadowRoot ? el.getRootNode().host : null);
// 1. Sideways scroll and anything poking past the right edge.
if (document.documentElement.scrollWidth > vw + 1) out.push({ kind: 'overflow', what: 'page scrolls sideways: ' + document.documentElement.scrollWidth + 'px wide in a ' + vw + 'px window' });
const seenOver = new Set();
for (const el of all('*')) {
    if (!visible(el) || ['HTML', 'BODY', 'SCRIPT', 'STYLE', 'HEAD', 'META', 'LINK', 'OPTION'].includes(el.tagName)) continue;
    const r = el.getBoundingClientRect();
    if (r.right > vw + 1 || r.left < -1) {
        // Skip children of something that is itself clipped or scrolls on purpose.
        let clipped = false;
        for (let p = parent(el); p; p = parent(p)) { const o = getComputedStyle(p); if (/(hidden|auto|scroll|clip)/.test(o.overflowX) && p.getBoundingClientRect().right <= vw + 1) { clipped = true; break; } }
        if (!clipped) { const key = name(el); if (!seenOver.has(key)) { seenOver.add(key); out.push({ kind: 'overflow', what: name(el) + ' sticks out: ' + Math.round(r.left) + ' to ' + Math.round(r.right) + ' in a ' + vw + 'px window' }); } }
    }
}
// 2. Controls: size, name, clipping.
const controls = all('button, a[href], select, textarea, input, [role=button], [role=link], [tabindex]:not([tabindex="-1"])').filter((el) => visible(el) && !el.disabled);
const nameOf = (el) => {
    if (el.getAttribute('aria-label')) return el.getAttribute('aria-label');
    const by = el.getAttribute('aria-labelledby');
    if (by) { const root = el.getRootNode(); const t = by.split(' ').map((id) => root.getElementById && root.getElementById(id)).filter(Boolean).map(clean).join(' '); if (t) return t; }
    if (el.labels && el.labels.length) return [...el.labels].map(clean).join(' ');
    if (el.title) return el.title;
    if (['BUTTON', 'A'].includes(el.tagName) || el.getAttribute('role')) return clean(el);
    return '';
};
for (const el of controls) {
    const type = (el.getAttribute('type') || '').toLowerCase();
    if (el.tagName === 'INPUT' && type === 'hidden') continue;
    const r = el.getBoundingClientRect();
    // A radio or checkbox is tapped through its label: measure the label if it has one.
    let box = r;
    if (el.tagName === 'INPUT' && ['radio', 'checkbox'].includes(type)) {
        const l = el.labels && el.labels[0];
        if (l) { const lr = l.getBoundingClientRect(); if (lr.width * lr.height > r.width * r.height) box = lr; }
    }
    if (el.tagName === 'INPUT' && type === 'file') { const l = el.labels && el.labels[0]; if (l) box = l.getBoundingClientRect(); }
    if (box.height < 43.5 || box.width < 43.5) {
        // Links inside a sentence are exempt from the size rule.
        const inline = el.tagName === 'A' && getComputedStyle(el).display === 'inline' && el.closest('p, li, span');
        if (!inline) out.push({ kind: 'tap-target', what: name(el) + ' is ' + Math.round(box.width) + 'x' + Math.round(box.height) + 'px' });
    }
    if (!nameOf(el).trim()) out.push({ kind: 'label', what: name(el) + ' has no accessible name' });
    if (r.right > vw + 1 || r.left < -1) out.push({ kind: 'clipped', what: name(el) + ' is partly off screen' });
}
for (const el of all('img')) {
    if (!visible(el)) continue;
    if (!el.hasAttribute('alt')) out.push({ kind: 'alt', what: name(el) + ' has no alt attribute' });
}
for (const el of all('svg')) {
    if (!visible(el)) continue;
    if (!el.getAttribute('aria-hidden') && !el.getAttribute('aria-label') && !el.getAttribute('role') && !el.querySelector('title') && !el.closest('button, a')) out.push({ kind: 'alt', what: 'svg without aria-hidden or a label: ' + name(el) });
}
// 3. Contrast of text against the first solid background behind it.
const parse = (c) => { const m = c.match(/rgba?\\(([^)]+)\\)/); if (!m) return null; const p = m[1].split(/[ ,\\/]+/).filter(Boolean).map(Number); return { r: p[0], g: p[1], b: p[2], a: p.length > 3 ? p[3] : 1 }; };
const lum = ({ r, g, b }) => { const f = (v) => { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); }; return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b); };
const over = (top, bottom) => ({ r: top.r * top.a + bottom.r * (1 - top.a), g: top.g * top.a + bottom.g * (1 - top.a), b: top.b * top.a + bottom.b * (1 - top.a), a: 1 });
const backdrop = (el) => {
    const layers = [];
    let stops = null;
    for (let p = el; p; p = parent(p)) {
        const s = getComputedStyle(p);
        if (s.backgroundImage !== 'none' && !stops) {
            if (/url\\(/.test(s.backgroundImage)) return { unknown: 'picture behind ' + name(p) };
            const found = (s.backgroundImage.match(/rgba?\\([^)]*\\)/g) || []).map(parse).filter(Boolean);
            if (!found.length) return { unknown: 'gradient with no colours on ' + name(p) };
            // Fading layers (transparent, translucent white) only blend with the colour underneath: judge the solid ones.
            stops = found.some((x) => x.a === 1) ? found.filter((x) => x.a === 1) : found;
        }
        const c = parse(s.backgroundColor);
        if (c && c.a > 0) { layers.push(c); if (c.a === 1) break; }
        if (stops && stops.every((x) => x.a === 1)) break;
    }
    let base = { r: 255, g: 255, b: 255, a: 1 };
    for (const l of layers.reverse()) base = over(l, base);
    if (stops) return { stops: stops.map((x) => over(x, base)) };
    return base;
};
const seenText = new Set();
for (const el of all('*')) {
    if (!visible(el) || ['SCRIPT', 'STYLE', 'OPTION'].includes(el.tagName)) continue;
    const own = [...el.childNodes].filter((n) => n.nodeType === 3 && n.textContent.trim()).map((n) => n.textContent.trim()).join(' ');
    if (!own || el.disabled) continue;
    const s = getComputedStyle(el);
    const fg = parse(s.color);
    const bgs = backdrop(el);
    if (!fg || bgs.unknown) { if (bgs && bgs.unknown) { const k = 'u' + bgs.unknown; if (!seenText.has(k)) { seenText.add(k); out.push({ kind: 'contrast-unchecked', what: bgs.unknown + ' (check by eye)' }); } } continue; }
    let ratio = 99; let bg = bgs;
    for (const cand of bgs.stops || [bgs]) {
        const f = over({ ...fg, a: fg.a * Number(s.opacity) }, cand);
        const [a, b] = [lum(f), lum(cand)].sort((x, y) => y - x);
        const r = (a + 0.05) / (b + 0.05);
        if (r < ratio) { ratio = r; bg = cand; }
    }
    const size = parseFloat(s.fontSize);
    const large = size >= 24 || (size >= 18.66 && Number(s.fontWeight) >= 700);
    if (ratio < (large ? 3 : 4.5)) { const k = name(el) + ratio.toFixed(1); if (!seenText.has(k)) { seenText.add(k); out.push({ kind: 'contrast', what: name(el) + ' "' + own.slice(0, 30) + '" is ' + ratio.toFixed(2) + ':1 (' + s.color + ' on rgb(' + [bg.r, bg.g, bg.b].map(Math.round).join(',') + ')), size ' + size + 'px' }); } }
}
return out;
`;

// Tab through the page and report order and visible focus. Runs one key at a time from Node.
const ACTIVE = `
let el = document.activeElement;
while (el && el.shadowRoot && el.shadowRoot.activeElement) el = el.shadowRoot.activeElement;
if (!el || el === document.body || el === document.documentElement) return null;
const r = el.getBoundingClientRect();
const s = getComputedStyle(el);
const t = clean(el).slice(0, 30);
const ring = (s.outlineStyle !== 'none' && parseFloat(s.outlineWidth) > 0) || (s.boxShadow && s.boxShadow !== 'none');
return { name: el.tagName.toLowerCase() + (el.getAttribute('name') ? '[name=' + el.getAttribute('name') + ']' : '') + (t ? ' "' + t + '"' : ''), top: Math.round(r.top + window.scrollY), left: Math.round(r.left), ring: Boolean(ring), tag: el.tagName };
`;

async function press(browser, key, code, vk) {
    for (const type of ['keyDown', 'keyUp']) {
        await browser.send('Input.dispatchKeyEvent', { type, key, code, windowsVirtualKeyCode: vk, nativeVirtualKeyCode: vk });
    }
}

async function focusOrder(browser) {
    const out = [];
    await browser.run('document.activeElement && document.activeElement.blur(); window.scrollTo(0, 0); return true;');
    const stops = [];
    for (let i = 0; i < 70; i++) {
        await press(browser, 'Tab', 'Tab', 9);
        const now = await browser.run(ACTIVE);
        if (!now) {
            break;
        }
        if (stops.length && stops.some((s) => s.name === now.name && s.top === now.top && s.left === now.left)) {
            break; // wrapped round
        }
        stops.push(now);
    }
    stops.forEach((s, i) => {
        if (!s.ring) {
            out.push({ kind: 'focus-visible', what: `${s.name} shows no focus ring (outline and shadow both off)` });
        }
        const p = stops[i - 1];
        if (p && s.top < p.top - 40) {
            out.push({ kind: 'focus-order', what: `focus goes up the page: ${p.name} (y ${p.top}) then ${s.name} (y ${s.top})` });
        }
    });
    if (!stops.length) {
        out.push({ kind: 'focus-order', what: 'Tab reached nothing' });
    }
    return out;
}

const findings = [];
const say = (line) => console.log(line);

async function check(browser, width, page, state) {
    const found = [...(await browser.run(AUDIT)), ...(await focusOrder(browser))];
    for (const f of found) {
        findings.push({ width, page, state, ...f });
        say(`${width}px | ${page} | ${state} | ${f.kind} | ${f.what}`);
    }
    say(`${width}px | ${page} | ${state} | scanned, ${found.length} finding(s)`);
}

async function setWidth(browser, width) {
    await browser.send('Emulation.setDeviceMetricsOverride', { width, height: width === 390 ? 844 : width === 768 ? 1024 : 900, deviceScaleFactor: 1, mobile: width < 768 });
}

async function open(browser, url, ready) {
    await browser.goto(url);
    await browser.until(`${url} to render`, `return all('${ready}').length > 0 && clean(document.body).length > 80;`);
    await new Promise((resolve) => setTimeout(resolve, 1500)); // images and fonts
}

async function makePhotos(dir) {
    const browser = await Browser.launch();
    try {
        const files = {};
        for (const [key, label] of [['id', 'Pretend ID document'], ['proof', 'Pretend bill']]) {
            await browser.run('document.body.innerHTML = `<h1 style="font:48px sans-serif">${args.label}</h1>`;', { label });
            files[key] = await browser.screenshot(join(dir, `${key}.jpg`));
        }
        return files;
    } finally {
        await browser.close();
    }
}

async function openAccount(browser, width, who, files) {
    const url = `${BASE_URL}/open-account`;
    await open(browser, url, 'input[name=saResident]');
    await check(browser, width, 'open-account', '0 before we start');
    await browser.click('input[name=saResident][value=Yes]');
    for (const field of ['firstName', 'lastName', 'idNumber', 'email', 'mobile']) {
        await browser.fill(`input[name=${field}]`, who[field]);
    }
    await browser.click('input[name=isWhatsApp][value=No]');
    await check(browser, width, 'open-account', '1 about you');
    await browser.chooseFile(FILE_INPUT, files.id);
    await browser.see('Not saved yet.');
    await check(browser, width, 'open-account', '1 about you, photo chosen');
    await browser.click('button', 'Next: where you live');
    await browser.see('Where you live', 'h2');
    await browser.until('the reference', `return all('.ref-number').map(clean).find((t) => t);`);
    await check(browser, width, 'open-account', '2 where you live');
    await browser.allowLocation(new URL(url).origin);
    await browser.click('button', 'Use my current location');
    await check(browser, width, 'open-account', '2 location permission prompt');
    await browser.click('button', 'Continue');
    await browser.see('Simulated lookup', '.badge');
    for (const field of ['street', 'suburb', 'city', 'postalCode']) {
        await browser.fill(`input[name=${field}]`, who[field]);
    }
    await browser.fill('select[name=province]', who.province);
    await browser.click('input[name=proofType][value=Bill]');
    const d = new Date(Date.now() - 10 * 864e5).toISOString().slice(0, 10);
    await browser.fill('input[type=date]', d);
    await browser.chooseFile(FILE_INPUT, files.proof);
    await browser.see('Address read from your document (simulated)', '.read');
    await check(browser, width, 'open-account', '2 where you live, filled');
    await browser.click('button', 'Next: South African tax');
    await browser.see('South African tax', 'h2');
    await check(browser, width, 'open-account', '3 South African tax');
    await browser.click('.lookup input[type=checkbox]');
    await browser.click('button', 'Look up my tax number');
    await browser.click('button', 'Yes, this is me');
    await browser.see('Confirmed.', '.ok');
    await check(browser, width, 'open-account', '3 South African tax, confirmed');
    await browser.click('button', 'Next: foreign tax');
    await browser.see('Foreign tax obligations', 'h2');
    await check(browser, width, 'open-account', '4 foreign tax');
    await browser.click('input[name=usPerson][value=No]');
    await browser.click('input[name=elsewhere][value=Yes]');
    await check(browser, width, 'open-account', '4 foreign tax, other country yes');
    await browser.click('input[name=elsewhere][value=No]');
    await browser.click('button', 'Next: review');
    await browser.see('Review and declare', 'h2');
    await check(browser, width, 'open-account', '5 review and declare');
    await browser.click('.confirm input[type=checkbox]');
    await browser.click('button[type=submit]', 'Submit');
    await browser.see('Application received', 'h2');
    await check(browser, width, 'open-account', '6 application received');
    // The waiting-list branch, which writes nothing until the form is sent: only look at it.
    await open(browser, url, 'input[name=saResident]');
    await browser.click('input[name=saResident][value=No]');
    await check(browser, width, 'open-account', '0 not a resident (waiting list form)');
}

async function main() {
    const runId = newRunId();
    const dir = mkdtempSync(join(tmpdir(), 'coinit-layout-photos-'));
    let wrote = false;
    try {
        const files = pages.includes('open-account') ? await makePhotos(dir) : {};
        for (const width of widths) {
            const browser = await Browser.launch();
            try {
                await setWidth(browser, width);
                if (pages.includes('home')) {
                    await open(browser, `${BASE_URL}/`, 'a, button');
                    await check(browser, width, 'home', 'top');
                }
                if (pages.includes('invest')) {
                    await open(browser, `${BASE_URL}/invest`, 'a, button, input');
                    await check(browser, width, 'invest', 'login gate');
                }
                if (pages.includes('open-account')) {
                    wrote = true;
                    try {
                        await openAccount(browser, width, applicant(runId, `layout${width}`), files);
                    } catch (e) {
                        say(`${width}px | open-account | run stopped: ${sanitise(e.message)}`);
                        findings.push({ width, page: 'open-account', state: 'run', kind: 'script-stopped', what: sanitise(e.message) });
                    }
                }
            } finally {
                await browser.close();
            }
        }
    } finally {
        await closeAll();
        rmSync(dir, { recursive: true, force: true });
        if (wrote) {
            try {
                await cleanUp(runId);
                const rest = await left(runId);
                say(`cleanup: left ${JSON.stringify(rest)}`);
            } catch (e) {
                say(`cleanup FAILED: ${sanitise(e.message)}. Run: node scripts/smoke/smoke.mjs --sweep`);
            }
        }
    }
    say(`${findings.length} finding(s) in total`);
    return findings.length === 0;
}

main().then(
    (ok) => (process.exitCode = ok ? 0 : 1),
    (e) => {
        console.error(sanitise(e.message));
        process.exitCode = 1;
    }
);

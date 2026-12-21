// A small Chrome DevTools Protocol driver, with no npm packages. Each Browser is a fresh profile: a guest.
import { spawn } from 'node:child_process';
import { existsSync, mkdtempSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';

const TIMEOUT = 45000;
const open = new Set();

export function findChrome() {
    if (process.env.CHROME) {
        return process.env.CHROME;
    }
    const cache = join(homedir(), '.cache', 'ms-playwright');
    const found = existsSync(cache)
        ? readdirSync(cache)
              .filter((name) => /^chromium-\d+$/.test(name))
              .sort((a, b) => Number(b.split('-')[1]) - Number(a.split('-')[1]))
              .flatMap((name) => ['chrome-linux64', 'chrome-linux'].map((dir) => join(cache, name, dir, 'chrome')))
        : [];
    for (const name of ['google-chrome', 'chromium', 'chromium-browser']) {
        found.push(...(process.env.PATH || '').split(delimiter).map((dir) => join(dir, name)));
    }
    const chrome = found.find((path) => existsSync(path));
    if (!chrome) {
        throw new Error('No Chrome found. Set CHROME to its path.');
    }
    return chrome;
}

// Runs in the page. Components keep their markup in shadow roots, so every search goes through them.
const HELPERS = `
const all = (selector, root = document) => {
    const found = [...root.querySelectorAll(selector)];
    for (const el of root.querySelectorAll('*')) {
        if (el.shadowRoot) found.push(...all(selector, el.shadowRoot));
    }
    return found;
};
const text = (node) => {
    if (node.nodeType === 3) return node.textContent;
    if (['SCRIPT', 'STYLE'].includes(node.nodeName)) return '';
    const kids = [...(node.shadowRoot ? node.shadowRoot.childNodes : []), ...node.childNodes];
    return kids.map(text).join(' ');
};
const clean = (node) => text(node).replace(/\\s+/g, ' ').trim();
`;

export class Browser {
    static async launch() {
        try {
            return await Browser.start([]);
        } catch (e) {
            // Some machines do not allow Chrome's sandbox. Only our own demo site is opened.
            return Browser.start(['--no-sandbox']);
        }
    }

    static async start(extra) {
        const browser = new Browser();
        browser.profile = mkdtempSync(join(tmpdir(), 'coinit-smoke-profile-'));
        open.add(browser);
        try {
            browser.process = spawn(findChrome(), ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${browser.profile}`,
                '--no-first-run', '--no-default-browser-check', '--window-size=1280,1000', ...extra, 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'], detached: true });
            await browser.connect(await browser.endpoint());
            return browser;
        } catch (e) {
            await browser.close();
            throw e;
        }
    }

    endpoint() {
        return new Promise((resolve, reject) => {
            let output = '';
            const timer = setTimeout(() => reject(new Error('Chrome did not start in time.')), 20000);
            this.process.stderr.on('data', (chunk) => {
                output += chunk;
                const match = /DevTools listening on (ws:\S+)/.exec(output);
                if (match) {
                    clearTimeout(timer);
                    resolve(match[1]);
                }
            });
            this.process.on('error', reject);
            this.process.on('exit', () => {
                clearTimeout(timer);
                reject(new Error('Chrome exited while starting.'));
            });
        });
    }

    async connect(url) {
        this.pending = new Map();
        this.nextId = 0;
        this.socket = new WebSocket(url);
        await new Promise((resolve, reject) => {
            this.socket.onopen = resolve;
            this.socket.onerror = () => reject(new Error('Could not connect to Chrome.'));
        });
        this.socket.onmessage = ({ data }) => {
            const message = JSON.parse(data);
            const waiting = this.pending.get(message.id);
            if (waiting) {
                this.pending.delete(message.id);
                if (message.error) {
                    waiting.reject(new Error(`${waiting.method}: ${message.error.message}`));
                } else {
                    waiting.resolve(message.result);
                }
            }
        };
        this.socket.onclose = () => {
            this.pending.forEach((waiting) => waiting.reject(new Error('Chrome closed.')));
            this.pending.clear();
        };
        const { targetInfos } = await this.send('Target.getTargets', {}, null);
        const page = targetInfos.find((target) => target.type === 'page');
        this.session = (await this.send('Target.attachToTarget', { targetId: page.targetId, flatten: true }, null)).sessionId;
        await this.send('Page.enable');
    }

    send(method, params = {}, session = this.session) {
        const id = ++this.nextId;
        return new Promise((resolve, reject) => {
            const timer = setTimeout(() => {
                this.pending.delete(id);
                reject(new Error(`${method}: no answer from Chrome.`));
            }, TIMEOUT);
            this.pending.set(id, {
                method,
                resolve: (value) => (clearTimeout(timer), resolve(value)),
                reject: (error) => (clearTimeout(timer), reject(error))
            });
            this.socket.send(JSON.stringify({ id, method, params, ...(session ? { sessionId: session } : {}) }));
        });
    }

    goto(url) {
        return this.send('Page.navigate', { url });
    }

    // Runs a function body in the page with the helpers and `args` in scope.
    async run(body, args = {}, byValue = true) {
        const { result, exceptionDetails } = await this.send('Runtime.evaluate', {
            expression: `(() => { ${HELPERS} const args = ${JSON.stringify(args)}; ${body} })()`,
            returnByValue: byValue
        });
        if (exceptionDetails) {
            throw new Error(`Page script failed: ${exceptionDetails.exception?.description || exceptionDetails.text}`);
        }
        return byValue ? result.value : result.objectId;
    }

    // Repeats a page function until it returns something truthy. `step` says what was being waited for.
    async until(step, body, args, byValue = true) {
        const end = Date.now() + TIMEOUT;
        let last;
        while (Date.now() < end) {
            try {
                const value = await this.run(body, args, byValue);
                if (value) {
                    return value;
                }
            } catch (e) {
                last = e; // The page may be between two documents.
            }
            await new Promise((resolve) => setTimeout(resolve, 200));
        }
        const alerts = await this.run(`return all('[role=alert]').map(clean).join(' | ');`).catch(() => '');
        throw new Error(`Timed out waiting for: ${step}.${alerts ? ` Page says: ${alerts}` : ''}${last ? ` (${last.message})` : ''}`);
    }

    see(wanted, selector = 'body') {
        return this.until(`"${wanted}" on the page`, `return all(args.selector).some((el) => clean(el).includes(args.wanted));`, { wanted, selector });
    }

    pageText() {
        return this.run('return clean(document.body);');
    }

    // Clicks the first element that is there and enabled; `label` narrows it by its text.
    click(selector, label) {
        return this.until(`to click ${label ? `"${label}"` : selector}`, `
            const el = all(args.selector).find((e) => !e.disabled && (!args.label || clean(e) === args.label));
            if (!el) return false;
            el.click();
            return true;`, { selector, label });
    }

    fill(selector, value) {
        return this.until(`to fill ${selector}`, `
            const el = all(args.selector)[0];
            if (!el || el.disabled) return false;
            const proto = el.tagName === 'SELECT' ? HTMLSelectElement.prototype : HTMLInputElement.prototype;
            Object.getOwnPropertyDescriptor(proto, 'value').set.call(el, args.value);
            el.dispatchEvent(new Event('input', { bubbles: true }));
            el.dispatchEvent(new Event('change', { bubbles: true }));
            return true;`, { selector, value });
    }

    // Types into a field as keystrokes. The text goes only to Chrome's input; it is not in any page script or error.
    async type(selector, text) {
        await this.until(`to focus ${selector}`, `
            const el = all(args.selector).find((e) => !e.disabled);
            if (!el) return false;
            el.focus();
            return true;`, { selector });
        await this.send('Input.insertText', { text });
        await this.until(`text in ${selector}`, 'return all(args.selector).some((e) => e.value.length > 0);', { selector });
    }

    // Empties every matching field, e.g. the login form before a failure screenshot.
    clear(selector) {
        return this.run(`
            for (const el of all(args.selector)) {
                Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set.call(el, '');
            }
            return true;`, { selector });
    }

    path() {
        return this.run('return location.pathname;');
    }

    value(selector) {
        return this.until(`a value in ${selector}`, 'return all(args.selector)[0]?.value;', { selector });
    }

    async chooseFile(selector, path) {
        const objectId = await this.until(`the file input ${selector}`, 'return all(args.selector).find((e) => !e.disabled);', { selector }, false);
        await this.send('DOM.setFileInputFiles', { objectId, files: [path] });
    }

    async allowLocation(origin) {
        await this.send('Browser.grantPermissions', { origin, permissions: ['geolocation'] }, null);
        await this.send('Emulation.setGeolocationOverride', { latitude: 0, longitude: 0, accuracy: 100 });
    }

    // A JPEG of the page as it is: a real, made-up "photo" for the uploads.
    // `full` takes the whole page, not only the window, so a step's buttons and messages below the fold are in it.
    async screenshot(path, { full = false } = {}) {
        const params = { format: 'jpeg', quality: 70 };
        if (full) {
            const { cssContentSize } = await this.send('Page.getLayoutMetrics');
            params.captureBeyondViewport = true;
            params.clip = { x: 0, y: 0, width: Math.ceil(cssContentSize.width), height: Math.min(Math.ceil(cssContentSize.height), 6000), scale: 1 };
        }
        const { data } = await this.send('Page.captureScreenshot', params);
        writeFileSync(path, Buffer.from(data, 'base64'));
        return path;
    }

    async close() {
        open.delete(this);
        this.socket?.close();
        const child = this.process;
        if (child && child.pid && child.exitCode === null && child.signalCode === null) {
            const gone = new Promise((resolve) => child.once('exit', resolve));
            // The whole process group, so that no helper is still writing the profile.
            process.kill(-child.pid, 'SIGKILL');
            await gone;
        }
        try {
            rmSync(this.profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
        } catch (e) {
            // A temporary profile left behind does not fail a run.
        }
    }
}

export async function closeAll() {
    await Promise.all([...open].map((browser) => browser.close()));
}

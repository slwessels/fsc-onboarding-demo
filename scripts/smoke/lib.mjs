// Pure helpers for the smoke test: made-up data, argument and log parsing.

export const SCENARIOS = ['happy', 'resume', 'mismatch'];

export function newRunId() {
    return Date.now().toString(36) + Math.random().toString(36).slice(2, 5);
}

// Every record the smoke test makes has an email starting with this. No run id means all of them.
export function emailPrefix(runId) {
    if (runId === undefined) {
        return 'zzdemo.';
    }
    if (!/^[a-z0-9]+$/.test(runId)) {
        throw new Error('A run id is letters and digits only.');
    }
    return `zzdemo.${runId}.`;
}

export function applicant(runId, scenario) {
    return {
        firstName: 'Zzdemo',
        lastName: 'Madeup',
        idNumber: '9004129999085',
        email: `${emailPrefix(runId)}${scenario}@example.com`,
        mobile: '082 555 0101',
        street: '1 Pretend Lane',
        suburb: 'Nowhere Park',
        city: 'Sampleton',
        province: 'Gauteng',
        postalCode: '0001'
    };
}

// The JSON after SMOKE: in a USER_DEBUG line. The log also echoes the source, which must not match.
export function markerFrom(log) {
    const match = /\|USER_DEBUG\|\[\d+\]\|\w+\|SMOKE:(.*)$/m.exec(log || '');
    if (!match) {
        throw new Error('The org gave no result.');
    }
    return JSON.parse(match[1]);
}

// Org output can name the org user or hold a login link: neither is ever printed.
export function sanitise(text) {
    return String(text)
        .replace(/https?:\/\/[^\s"']*(salesforce|force\.com)[^\s"']*/gi, '<org link>')
        .replace(/[\w.+-]+@(?!example\.com(?![\w-]|\.\w))[\w.-]+/g, '<user>')
        .replace(/[0-9a-f]{64}/gi, '<resume code>')
        .replace(/00D[\w!.]{12,}/g, '<token>')
        .slice(0, 600);
}

export function daysAgo(days, now = new Date()) {
    return new Date(now.getTime() - days * 86400000).toISOString().slice(0, 10);
}

export function parseArgs(argv) {
    const options = { sweep: false, only: [...SCENARIOS] };
    for (let i = 0; i < argv.length; i++) {
        if (argv[i] === '--sweep') {
            options.sweep = true;
        } else if (argv[i] === '--only' && SCENARIOS.includes(argv[i + 1])) {
            options.only = [argv[++i]];
        } else {
            throw new Error(`Usage: smoke.mjs [--only ${SCENARIOS.join('|')}] [--sweep]`);
        }
    }
    return options;
}

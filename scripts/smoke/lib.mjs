// Pure helpers for the smoke test: made-up data, argument and log parsing.

export const SCENARIOS = ['happy', 'resume', 'mismatch', 'approve', 'refer', 'thandi'];

// Runs only on request: `invest` signs in as the demo customer, so it is not part of the default run.
export const ONLY = [...SCENARIOS, 'invest'];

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
        runId,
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
        .replace(/(?<!\d)\d{9}(\d{4})(?!\d)/g, '*********$1')
        .slice(0, 600);
}

/** sanitise, after first hiding each secret (the demo customer's password and login name) wherever it appears. */
export function scrub(text, secrets = []) {
    let out = String(text);
    for (const secret of secrets) {
        if (secret) {
            out = out.split(secret).join('<hidden>');
        }
    }
    return sanitise(out);
}

// ---------- invest walk (smoke.mjs --only invest) ----------

/** What the invest walk chooses, and what the review and the saved Case must then say. */
export const INVEST = {
    amount: 500,
    goal: 'Rainy day',
    risk: 'Balanced',
    source: 'Salary',
    sars: 'No',
    pepSelf: 'No',
    pepAssociate: 'No',
    review: [
        ['Monthly amount', 'R 500'],
        ['Goal', 'Rainy day'],
        ['Risk level', 'Balanced'],
        ['Source of funds', 'Salary'],
        ['Permission to retrieve tax number from SARS', 'No'],
        ['Public official declared', 'No']
    ],
    subject: 'CoinIT demo investment request: Rainy day'
};

/** A Salesforce Case Id (key prefix 500), 15 or 18 characters: the only kind the invest cleanup deletes. */
export function isCaseId(id) {
    return typeof id === 'string' && /^500[a-zA-Z0-9]{12}(?:[a-zA-Z0-9]{3})?$/.test(id);
}

/** The counts that differ between before and after, as "name before -> after". Empty when the run left the org as it found it. */
export function countChanges(before, after) {
    const names = [...new Set([...Object.keys(before), ...Object.keys(after)])];
    return names.filter((n) => before[n] !== after[n]).map((n) => `${n} ${before[n]} -> ${after[n]}`);
}

export function daysAgo(days, now = new Date()) {
    return new Date(now.getTime() - days * 86400000).toISOString().slice(0, 10);
}

export function parseArgs(argv) {
    const options = { sweep: false, only: [...SCENARIOS] };
    for (let i = 0; i < argv.length; i++) {
        if (argv[i] === '--sweep') {
            options.sweep = true;
        } else if (argv[i] === '--only' && ONLY.includes(argv[i + 1])) {
            options.only = [argv[++i]];
        } else {
            throw new Error(`Usage: smoke.mjs [--only ${ONLY.join('|')}] [--sweep]`);
        }
    }
    return options;
}

/** The date of birth in a 13-digit ID number (YYMMDD, the latest century not in the future), or null. Same rule as the R1 flow. */
export function birthDateFromId(id, now = new Date()) {
    if (!/^\d{13}$/.test(id)) {
        return null;
    }
    const yy = Number(id.slice(0, 2));
    const month = Number(id.slice(2, 4));
    const day = Number(id.slice(4, 6));
    const year = (yy > now.getUTCFullYear() % 100 ? 1900 : 2000) + yy;
    const date = new Date(Date.UTC(year, month - 1, day));
    if (date.getUTCFullYear() !== year || date.getUTCMonth() !== month - 1 || date.getUTCDate() !== day) {
        return null;
    }
    return date.toISOString().slice(0, 10);
}

// ---------- permutation test (permutations.mjs) ----------

/** The permutations, in report order. `expected` is what the site SHOULD do; the script checks it against the live site. */
export const PERMUTATIONS = [
    { n: 1, key: 'everyday', name: 'Everyday account, matching demo ID, matching proof', expected: 'Submitted: one Lead (Submitted), one Application Form, CI- reference, address check Match, ID masked; officer approval opens a Checking account with zero balance' },
    { n: 2, key: 'savings', name: 'Savings account', expected: 'Submitted with account type Savings, one Application Form; officer referral puts it on hold with no account' },
    { n: 3, key: 'badid', name: 'Demo ID 9998: the simulated register has a different surname', expected: 'Accepted at the form (length check only); back office ID check does not match and approval is blocked' },
    { n: 4, key: 'badproof', name: 'Proof file named mismatch.jpg', expected: 'Submitted; back office address check says Mismatch' },
    { n: 5, key: 'wa-yes', name: 'WhatsApp yes, with consent', expected: 'Lead keeps WhatsApp yes, consent given, consent time stamped' },
    { n: 6, key: 'wa-no', name: 'WhatsApp no', expected: 'Lead keeps WhatsApp no, no consent, no consent time' },
    { n: 7, key: 'us-yes', name: 'Foreign tax: US person yes', expected: 'Submitted; tax review required; United States among the tax residencies' },
    { n: 8, key: 'other-country', name: 'Foreign tax: other country yes', expected: 'Submitted; tax review required; the other country among the tax residencies' },
    { n: 9, key: 'no-tin', name: 'No South African tax number, with a reason', expected: 'Submitted; the reason is kept instead of a number' },
    { n: 10, key: 'waitlist', name: 'Not a resident: waiting list', expected: 'A waiting-list Lead, no Application Form, no application reference' },
    { n: 11, key: 'short-id', name: 'ID number of the wrong length', expected: 'Refused on screen 1 with a clear message; nothing saved' },
    { n: 12, key: 'long-names', name: 'Very long and accented names', expected: 'Submitted; first name kept whole up to 40 characters and last name up to 80, accents intact' },
    { n: 13, key: 'no-id-photo', name: 'Missing ID photo', expected: 'Refused on screen 1 with a clear message; nothing saved' },
    { n: 14, key: 'bad-files', name: 'Oversized, text and unreadable files as ID photo; a PDF', expected: 'The oversized file, a .txt file and a text file renamed .jpg are each refused with a clear message; a PDF is accepted (file name shown); nothing saved' },
    { n: 15, key: 'resume', name: 'Leave at screen 2, resume, finish', expected: 'The link opens screen 2 with the same reference; finishing gives one Lead and one Application Form' },
    { n: 16, key: 'same-email', name: 'Same email submitted twice', expected: 'The second (same email, other letter case) is accepted as a separate application with its own reference and one form, and flagged Possible_Duplicate__c with Duplicate_Of__c = the first reference. The first is not flagged. Never merged, never blocked' },
    { n: 17, key: 'pdf-proof', name: 'Proof of address as a PDF', expected: 'Submitted; the PDF is saved, the officer panel can open it, address check Match' },
    { n: 18, key: 'pdf-mismatch', name: 'Proof of address as mismatch.pdf', expected: 'Submitted; back office address check says Mismatch' }
];

export function parsePermutationArgs(argv) {
    const keys = PERMUTATIONS.map((p) => p.key);
    const options = { sweep: false, only: [...keys], report: null, officer: true };
    for (let i = 0; i < argv.length; i++) {
        if (argv[i] === '--sweep') {
            options.sweep = true;
        } else if (argv[i] === '--only' && argv[i + 1]) {
            options.only = argv[++i].split(',');
            options.officer = false;
            const bad = options.only.filter((k) => !keys.includes(k));
            if (bad.length) {
                throw new Error(`Unknown permutation: ${bad.join(', ')}. Known: ${keys.join(', ')}`);
            }
        } else if (argv[i] === '--report' && argv[i + 1]) {
            options.report = argv[++i];
        } else {
            throw new Error(`Usage: permutations.mjs [--only ${keys.join(',')}] [--report path] [--sweep]`);
        }
    }
    return options;
}

/** Any 13-digit run becomes ********* plus its last four digits. Applied to everything printed or written. */
export function maskIds(text) {
    return String(text).replace(/(?<!\d)\d{9}(\d{4})(?!\d)/g, '*********$1');
}

/** A string of exactly `length` characters made by repeating `chunk` (all single-character letters), for name limits. */
export function padTo(chunk, length) {
    return chunk.repeat(Math.ceil(length / chunk.length)).slice(0, length);
}

const cell = (text) => maskIds(String(text ?? '')).replace(/\|/g, '/').replace(/\s+/g, ' ').trim();

export const NOTES_MARK = '<!-- notes: kept when the report is rewritten -->';

/** docs/test-report.md. `results`: {n, name, expected, actual, pass, bug}. `extras`: the same, for the officer flow and cleanup. */
export function renderReport({ date, site, runId, results, extras = [], notes = '' }) {
    const row = (r) => `| ${r.n} | ${cell(r.name)} | ${cell(r.expected)} | ${cell(r.actual)} | ${r.pass ? 'PASS' : 'FAIL'} | ${cell(r.bug || '')} |`;
    const head = '| # | Permutation | Expected | Actual | Result | Bug found |\n|---|---|---|---|---|---|';
    const all = [...results, ...extras];
    const bugs = all.filter((r) => r.bug || !r.pass);
    const lines = [
        '# Permutation test report',
        '',
        `Run ${date} against ${site}. Made-up data only; every ID number is masked. Every record the run made (email prefix zzdemo.) was deleted at the end. Run id ${runId}.`,
        '',
        `Result: ${results.filter((r) => r.pass).length} of ${results.length} permutations passed.`,
        '',
        head,
        ...results.map(row),
        '',
        '## Officer flow and cleanup',
        '',
        head,
        ...extras.map(row),
        '',
        '## Bugs and findings',
        '',
        ...(bugs.length ? bugs.map((r) => `- #${r.n} ${cell(r.name)}: ${cell(r.bug || r.actual)}`) : ['None found in this run.']),
        '',
        NOTES_MARK,
        notes.trim() ? '\n' + notes.trim() + '\n' : ''
    ];
    return maskIds(lines.join('\n'));
}

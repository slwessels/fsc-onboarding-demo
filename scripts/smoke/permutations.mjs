// Permutation test of the live CoinIT site, as a guest, with made-up data and made-up generated images. See README.md.
// Writes docs/test-report.md. Every record it makes has an email starting zzdemo. and is deleted at the end.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Browser, closeAll } from './browser.mjs';
import { NOTES_MARK, PERMUTATIONS, applicant, daysAgo, maskIds, newRunId, padTo, parsePermutationArgs, renderReport, sanitise } from './lib.mjs';
import { cleanUp, decide, landed, left, officerView } from './org.mjs';

const BASE_URL = (process.env.BASE_URL || 'https://test9.my.site.com/coinit').replace(/\/$/, '');
const PAGE = `${BASE_URL}/open-account`;
const REFERENCE = /^CI-\d{4}-\d{6}$/;
const FILE_INPUT = 'input.file-input:not([capture])';
const REPORT = join(dirname(fileURLToPath(import.meta.url)), '..', '..', 'docs', 'test-report.md');

// Printed output never holds a full ID number, resume code or org link.
const say = (line) => console.log(maskIds(sanitise(line)));
const sha = (text) => createHash('sha256').update(text, 'utf8').digest('hex');

// ----- the screens -----
async function reference(browser) {
    const shown = await browser.until('the application reference', `return all('.ref-number').map(clean).find((t) => t);`);
    assert.match(shown, REFERENCE, 'the reference shown');
    return shown;
}

/** Fills screen 1. `file` is the ID photo, or null for none. Stops before Next. */
async function fillAboutYou(browser, who, { file, whatsApp = 'No', consent = false, accountType = 'Everyday' }) {
    await browser.goto(PAGE);
    await browser.click('input[name=saResident][value=Yes]');
    for (const field of ['firstName', 'lastName', 'idNumber', 'email', 'mobile']) {
        await browser.fill(`input[name=${field}]`, who[field]);
    }
    await browser.click(`input[name=isWhatsApp][value=${whatsApp}]`);
    if (consent) {
        await browser.click('label.confirm input[type=checkbox]');
    }
    await browser.click(`input[name=accountType][value=${accountType}]`);
    if (file) {
        await browser.chooseFile(FILE_INPUT, file);
        await browser.see('Not saved yet.');
    }
}

async function aboutYou(browser, who, options) {
    await fillAboutYou(browser, who, options);
    await browser.click('button', 'Next: where you live');
    await browser.see('Where you live', 'h2');
}

async function whereYouLive(browser, who, proof) {
    await browser.allowLocation(new URL(PAGE).origin);
    await browser.click('button', 'Use my current location');
    await browser.click('button', 'Continue');
    await browser.see('Simulated lookup', '.badge');
    for (const field of ['street', 'suburb', 'city', 'postalCode']) {
        await browser.value(`input[name=${field}]`);
    }
    for (const field of ['street', 'suburb', 'city', 'postalCode']) {
        await browser.fill(`input[name=${field}]`, who[field]);
    }
    await browser.fill('select[name=province]', who.province);
    await browser.click('input[name=proofType][value=Bill]');
    await browser.fill('input[type=date]', daysAgo(10));
    await browser.chooseFile(FILE_INPUT, proof);
    await browser.see('Address read from your document (simulated)', '.read');
    await browser.click('button', 'Next: South African tax');
}

async function lookUp(browser, id) {
    await browser.click(`input[type=checkbox][data-id${id}]`);
    await browser.click(`button[data-id${id}]`, 'Look up my tax number');
    await browser.click(`button[data-id${id}]`, 'Yes, this is me');
}

/** Screens 3 and 4. tax.sa: 'lookup' or 'reason'. tax.us: true or false. tax.other: a country name or null. */
async function tax(browser, { sa = 'lookup', us = false, other = null } = {}) {
    await browser.see('South African tax', 'h2');
    if (sa === 'lookup') {
        await browser.click('.lookup input[type=checkbox]');
        await browser.click('button', 'Look up my tax number');
        await browser.click('button', 'Yes, this is me');
        await browser.see('Confirmed.', '.ok');
    } else {
        await browser.click('button', 'I do not have a tax number');
        await browser.fill('select[data-field=noTinReason]', 'A');
    }
    await browser.click('button', 'Next: foreign tax');
    await browser.see('Foreign tax obligations', 'h2');
    await browser.click(`input[name=usPerson][value=${us ? 'Yes' : 'No'}]`);
    await browser.click(`input[name=elsewhere][value=${other ? 'Yes' : 'No'}]`);
    if (us) {
        await lookUp(browser, '=us');
    }
    if (other) {
        await browser.fill('input[data-field=country]', other);
        await lookUp(browser, '^=other');
    }
    await browser.click('button', 'Next: review');
}

async function review(browser, who) {
    await browser.see('Review and declare', 'h2');
    await browser.see('ID document: Saved');
    await browser.see('Proof of address: Saved');
    const text = await browser.pageText();
    assert.ok(!text.includes(who.idNumber), 'the full ID number is on the review');
    await browser.click('.confirm input[type=checkbox]');
    await browser.click('button[type=submit]', 'Submit');
    await browser.see('Application received', 'h2');
    return reference(browser);
}

/** The whole journey for one applicant, in a fresh browser. Returns the reference. */
async function journey(who, ctx, { about = {}, proof = ctx.files.proof, taxAnswers = {} } = {}) {
    const browser = await Browser.launch();
    ctx.browser = browser;
    await aboutYou(browser, who, { file: ctx.files.id, ...about });
    const early = await reference(browser);
    await whereYouLive(browser, who, proof);
    await tax(browser, taxAnswers);
    const shown = await review(browser, who);
    assert.equal(shown, early, 'the reference changed between screen 1 and submit');
    return shown;
}

// ----- what landed in the org -----
async function theLeads(email, wanted = 1) {
    let result;
    for (let tries = 0; tries < 8; tries++) {
        result = await landed(email);
        if (result.leads.length >= wanted && result.leads.every((l) => l.forms >= 1 || l.appStatus !== 'Submitted')) {
            break;
        }
        await new Promise((r) => setTimeout(r, 2000)); // the Application Form is made by a flow just after submit
    }
    return result.leads;
}

/** Common checks for one submitted application: Lead status, one form, reference format, masked ID, both photos. */
async function submitted(who, shown) {
    const leads = await theLeads(who.email);
    assert.equal(leads.length, 1, `Leads for this email: ${leads.length}`);
    const [lead] = leads;
    assert.equal(lead.status, 'Submitted', 'Lead status');
    assert.equal(lead.appStatus, 'Submitted', 'application status');
    assert.equal(lead.forms, 1, `Application Forms: ${lead.forms}`);
    assert.equal(lead.reference, shown, 'reference in the org');
    assert.match(lead.reference, REFERENCE, 'reference format');
    assert.equal(lead.maskedId, '*********' + who.idNumber.slice(-4), 'masked ID');
    assert.equal(lead.photos >= 2, true, `photos stored: ${lead.photos}`);
    return lead;
}

const facts = (shown, lead) => `${shown}, Lead ${lead.status}, ${lead.forms} form, ID ${lead.maskedId}`;

// ----- the permutations: each returns { actual, bug? } and throws on a failed check -----
const run = {
    async everyday(who, ctx) {
        const shown = await journey(who, ctx);
        const lead = await submitted(who, shown);
        assert.equal(lead.accountType, 'Everyday');
        const view = await officerView(who.email);
        assert.equal(view.maskedId, '*********' + who.idNumber.slice(-4), 'officer masked ID');
        assert.equal(view.fullIdOnScreen, false, 'full ID on the officer view');
        assert.equal(view.matches, true, 'ID check verdict: ' + view.verdict);
        assert.equal(view.addressResult, 'match', 'address check');
        ctx.keep.everyday = who.email;
        return { actual: `${facts(shown, lead)}; both checks match; officer view shows masked ID only` };
    },

    async savings(who, ctx) {
        const shown = await journey(who, ctx, { about: { accountType: 'Savings' } });
        const lead = await submitted(who, shown);
        assert.equal(lead.accountType, 'Savings', 'account type');
        ctx.keep.savings = who.email;
        return { actual: `${facts(shown, lead)}, account Savings` };
    },

    async badid(who, ctx) {
        who.idNumber = '9201189998086'; // demo sequence 9998: the simulated register has a different surname
        const shown = await journey(who, ctx);
        const lead = await submitted(who, shown);
        const view = await officerView(who.email);
        assert.equal(view.matches, false, 'the ID check should not match: ' + view.verdict);
        const d = await decide(who.email, 'Approve');
        assert.equal(d.outcome, 'NotAllowed', `approval of an ID that fails the check gave: ${d.outcome}`);
        assert.equal(d.hasAccount, false, 'an account was made for an ID that fails the check');
        return { actual: `${facts(shown, lead)}; back office says "${view.verdict}"; approval blocked` };
    },

    async badproof(who, ctx) {
        const shown = await journey(who, ctx, { proof: ctx.files.mismatch });
        const lead = await submitted(who, shown);
        const view = await officerView(who.email);
        assert.equal(view.addressResult, 'mismatch', 'address check');
        return { actual: `${facts(shown, lead)}; address check Mismatch` };
    },

    async 'wa-yes'(who, ctx) {
        const shown = await journey(who, ctx, { about: { whatsApp: 'Yes', consent: true } });
        const lead = await submitted(who, shown);
        assert.deepEqual([lead.isWhatsApp, lead.consent, lead.consentAt], [true, true, true], 'WhatsApp yes, consent, consent time');
        return { actual: `${facts(shown, lead)}; WhatsApp yes, consent given and time stamped` };
    },

    async 'wa-no'(who, ctx) {
        const shown = await journey(who, ctx, { about: { whatsApp: 'No' } });
        const lead = await submitted(who, shown);
        assert.deepEqual([lead.isWhatsApp, lead.consent, lead.consentAt], [false, false, false], 'WhatsApp no, no consent, no consent time');
        return { actual: `${facts(shown, lead)}; WhatsApp no, no consent` };
    },

    async 'us-yes'(who, ctx) {
        const shown = await journey(who, ctx, { taxAnswers: { us: true } });
        const lead = await submitted(who, shown);
        assert.equal(lead.usPerson, true, 'US person');
        assert.equal(lead.taxReview, true, 'tax review required');
        assert.match(lead.tax || '', /United States/, 'the US among the residencies');
        return { actual: `${facts(shown, lead)}; US person, tax review required` };
    },

    async 'other-country'(who, ctx) {
        const shown = await journey(who, ctx, { taxAnswers: { other: 'Canada' } });
        const lead = await submitted(who, shown);
        assert.equal(lead.usPerson, false, 'US person');
        assert.equal(lead.taxReview, true, 'tax review required');
        assert.match(lead.tax || '', /Canada/, 'Canada among the residencies');
        return { actual: `${facts(shown, lead)}; Canada recorded, tax review required` };
    },

    async 'no-tin'(who, ctx) {
        const shown = await journey(who, ctx, { taxAnswers: { sa: 'reason' } });
        const lead = await submitted(who, shown);
        assert.ok(lead.tax && !/\*{4,}/.test(lead.tax.split('\n')[0]), 'a tax number was recorded: ' + lead.tax);
        assert.match(lead.tax, /reason A/, 'the reason is kept: ' + lead.tax);
        return { actual: `${facts(shown, lead)}; reason kept: ${lead.tax.replace(/\s+/g, ' ').slice(0, 120)}` };
    },

    async waitlist(who, ctx) {
        const browser = await Browser.launch();
        ctx.browser = browser;
        await browser.goto(PAGE);
        await browser.click('input[name=saResident][value=No]');
        await browser.fill('input[name=waitName]', `${who.firstName} ${who.lastName}`);
        await browser.fill('input[name=waitEmail]', who.email);
        await browser.click('button[type=submit]', 'Join the waiting list');
        await browser.see('You are on the waiting list.');
        const leads = await theLeads(who.email, 1);
        assert.equal(leads.length, 1, `Leads: ${leads.length}`);
        assert.equal(leads[0].waiting, true, 'not marked as a waiting-list Lead');
        assert.equal(leads[0].forms, 0, 'an Application Form was made for the waiting list');
        assert.equal(leads[0].reference, null, 'a reference was given');
        return { actual: `Waiting-list Lead (status ${leads[0].status}), 0 forms, no reference` };
    },

    async 'short-id'(who, ctx) {
        who.idNumber = '12345';
        const browser = (ctx.browser = await Browser.launch());
        await fillAboutYou(browser, who, { file: ctx.files.id });
        await browser.click('button', 'Next: where you live');
        await browser.see('It should be 13 digits');
        const leads = (await landed(who.email)).leads;
        assert.equal(leads.length, 0, 'a Lead was saved for a bad ID');
        return { actual: 'Refused: "It should be 13 digits"; 0 Leads' };
    },

    async 'long-names'(who, ctx) {
        who.firstName = padTo('Zoë Ñandi Çelik-Ørsted Ünal Łukasz ', 40);
        who.lastName = padTo('van der Merwe-Ümlaut Ångström Białystok Þórsdóttir ', 80);
        const shown = await journey(who, ctx);
        const lead = await submitted(who, shown);
        assert.deepEqual([lead.firstLength, lead.lastLength], [40, 80], 'name lengths kept');
        assert.equal(lead.firstSha, sha(who.firstName), 'first name changed (accents lost?)');
        assert.equal(lead.lastSha, sha(who.lastName), 'last name changed (accents lost?)');
        return { actual: `${facts(shown, lead)}; names kept whole at 40 and 80 characters, accents intact` };
    },

    async 'no-id-photo'(who, ctx) {
        const browser = (ctx.browser = await Browser.launch());
        await fillAboutYou(browser, who, { file: null });
        await browser.click('button', 'Next: where you live');
        await browser.see('Please add a photo of your ID document.');
        assert.equal((await landed(who.email)).leads.length, 0, 'a Lead was saved without an ID photo');
        return { actual: 'Refused: "Please add a photo of your ID document."; 0 Leads' };
    },

    async 'bad-files'(who, ctx) {
        const seen = [];
        for (const [label, file, message] of [['oversized (16 MB) .jpg', ctx.files.big, 'too large'], ['oversized (2 MB) .pdf', ctx.files.bigPdf, 'too large'], ['text file (.txt)', ctx.files.txt, 'JPG or PNG'], ['text renamed .jpg', ctx.files.fake, 'could not read']]) {
            const browser = (ctx.browser = await Browser.launch());
            try {
                await fillAboutYou(browser, who, { file: null });
                await browser.chooseFile(FILE_INPUT, file);
                await browser.until(`the refusal of the ${label}`, `return clean(document.body).includes(args.message) || clean(document.body).includes('Not saved yet.') && 'saved';`, { message });
                const text = await browser.pageText();
                assert.ok(text.includes(message), `the ${label} was not refused with "${message}"`);
                await browser.click('button', 'Next: where you live');
                await browser.see('Please add a photo of your ID document.');
                seen.push(label);
            } finally {
                await browser.close();
            }
        }
        // A PDF is now accepted (owner decision 2026-12-12): the page keeps it, shows its name and gives no refusal.
        const browser = (ctx.browser = await Browser.launch());
        try {
            await fillAboutYou(browser, who, { file: ctx.files.pdf });
            const text = await browser.pageText();
            assert.ok(text.includes('notes.pdf'), 'the PDF name is not shown');
            assert.ok(!text.includes('JPG or PNG photo, or a PDF.'), 'the PDF was refused');
        } finally {
            await browser.close();
        }
        assert.equal((await landed(who.email)).leads.length, 0, 'a Lead was saved with a refused file');
        return { actual: `Refused with a message: ${seen.join(', ')}; PDF accepted (file icon and name shown); 0 Leads` };
    },

    async resume(who, ctx) {
        let browser = (ctx.browser = await Browser.launch());
        await aboutYou(browser, who, { file: ctx.files.id });
        const first = await reference(browser);
        const link = await browser.value('.resume-link');
        assert.ok(link.startsWith(`${PAGE}#resume=${first}.`), 'the resume link is not for this page and reference');
        await browser.close();
        browser = ctx.browser = await Browser.launch(); // nothing remembered: only the link can bring it back
        await browser.goto(link);
        await browser.see('Welcome back.');
        await browser.see('Where you live', 'h2');
        assert.equal(await reference(browser), first, 'the reference after resuming');
        await whereYouLive(browser, who, ctx.files.proof);
        await tax(browser);
        const shown = await review(browser, who);
        assert.equal(shown, first, 'the reference changed after resume');
        const lead = await submitted(who, shown);
        return { actual: `${facts(shown, lead)}; resumed on screen 2 with the same reference, then finished` };
    },

    async 'same-email'(who, ctx) {
        const first = await journey(who, ctx);
        await ctx.browser.close();
        // The same email in other letter case: accepted as normal, and flagged for the officer (owner decision 2026-12-12).
        const again = { ...who, email: who.email.toUpperCase() };
        const second = await journey(again, ctx);
        const leads = await theLeads(who.email, 2);
        assert.equal(leads.length, 2, `Leads: ${leads.length}`);
        assert.notEqual(second, first, 'both submissions got the same reference');
        assert.ok(leads.every((l) => l.forms === 1 && l.appStatus === 'Submitted'), 'each application should be submitted with one form');
        const [one, two] = leads;
        assert.equal(one.reference, first, 'the first Lead is not the first reference');
        assert.equal(one.possibleDuplicate, false, 'the first application was flagged');
        assert.equal(two.reference, second, 'the second Lead is not the second reference');
        assert.equal(two.possibleDuplicate, true, 'the second application was not flagged');
        assert.equal(two.duplicateOf, first, 'the flag names the first reference');
        return { actual: `Second accepted as a separate application (${leads.length} Leads, ${second} differs from ${first}, one form each); second flagged Possible duplicate of ${first}, first not flagged` };
    },

    async 'pdf-proof'(who, ctx) {
        const shown = await journey(who, ctx, { proof: ctx.files.proofPdf });
        const lead = await submitted(who, shown);
        assert.ok(lead.pdfs >= 1, `PDF files stored: ${lead.pdfs}`);
        const view = await officerView(who.email);
        assert.equal(view.proofPdf, true, 'the officer panel does not know the proof is a PDF');
        assert.equal(view.proofPhotoLink, true, 'the officer has no link to the proof');
        assert.equal(view.addressResult, 'match', 'address check');
        return { actual: `${facts(shown, lead)}; PDF proof saved, officer can open it, address check Match` };
    },

    async 'pdf-mismatch'(who, ctx) {
        const shown = await journey(who, ctx, { proof: ctx.files.mismatchPdf });
        const lead = await submitted(who, shown);
        const view = await officerView(who.email);
        assert.equal(view.proofPdf, true, 'the proof is not a PDF');
        assert.equal(view.addressResult, 'mismatch', 'address check');
        return { actual: `${facts(shown, lead)}; PDF proof, address check Mismatch` };
    }
};

// ----- made-up files -----
async function makeFiles(dir) {
    const browser = await Browser.launch();
    try {
        const files = {};
        for (const [key, name, label] of [['id', 'id.jpg', 'Pretend ID document'], ['proof', 'proof.jpg', 'Pretend bill'], ['mismatch', 'mismatch.jpg', 'Pretend bill, wrong address']]) {
            await browser.run('document.body.innerHTML = `<h1 style="font:48px sans-serif">${args.label}</h1>`;', { label });
            files[key] = await browser.screenshot(join(dir, name));
        }
        files.big = join(dir, 'big.jpg');
        writeFileSync(files.big, Buffer.alloc(16_000_000, 1));
        files.bigPdf = join(dir, 'big.pdf');
        writeFileSync(files.bigPdf, Buffer.concat([Buffer.from('%PDF-1.4\n'), Buffer.alloc(2_000_000, 32)]));
        // Small made-up PDFs: the server checks the first bytes (%PDF) and the page does not open them.
        for (const [key, name] of [['pdf', 'notes.pdf'], ['proofPdf', 'statement.pdf'], ['mismatchPdf', 'mismatch.pdf']]) {
            files[key] = join(dir, name);
            writeFileSync(files[key], '%PDF-1.4\n% made-up demo file\n%%EOF\n');
        }
        files.txt = join(dir, 'notes.txt');
        writeFileSync(files.txt, 'Plain text, not a document.');
        files.fake = join(dir, 'fake.jpg');
        writeFileSync(files.fake, 'This is text, not a picture.');
        return files;
    } finally {
        await browser.close();
    }
}

async function reportCleanUp(runId) {
    try {
        const gone = await cleanUp(runId);
        const rest = await left(runId);
        const ok = Object.values(rest).every((n) => n === 0);
        const r = gone.removed;
        const actual = `deleted ${r.leads} Leads, ${r.forms} Application Forms, ${r.personAccounts} person accounts, ${r.financialAccounts} financial accounts, ${r.tasks} tasks; left ${JSON.stringify(rest)}`;
        say(`${ok ? 'PASS' : 'FAIL'} cleanup: ${actual}`);
        return { ok, actual };
    } catch (e) {
        say(`FAIL cleanup: ${e.message} Run: node scripts/smoke/permutations.mjs --sweep`);
        return { ok: false, actual: sanitise(e.message) };
    }
}

async function main() {
    const options = parsePermutationArgs(process.argv.slice(2));
    if (options.sweep) {
        return (await reportCleanUp()).ok;
    }
    const runId = newRunId();
    const dir = mkdtempSync(join(tmpdir(), 'coinit-perm-'));
    let stopping;
    const stop = () => {
        stopping ??= (async () => {
            say('Stopping: cleaning up.');
            await closeAll();
            await reportCleanUp(runId);
            rmSync(dir, { recursive: true, force: true });
            process.exit(130);
        })();
    };
    process.on('SIGINT', stop);
    process.on('SIGTERM', stop);

    say(`Permutation run ${runId} on ${PAGE}`);
    const results = [];
    const extras = [];
    const keep = {};
    let cleaned = { ok: true };
    try {
        const files = await makeFiles(dir);
        for (const p of PERMUTATIONS.filter((x) => options.only.includes(x.key))) {
            if (stopping) {
                break;
            }
            const ctx = { files, keep };
            const result = { n: p.n, name: p.name, expected: p.expected };
            try {
                Object.assign(result, await run[p.key](applicant(runId, p.key), ctx), { pass: true });
            } catch (e) {
                Object.assign(result, { pass: false, actual: `Check failed: ${sanitise(e.message)}`, bug: `${sanitise(e.message)}` });
                const shot = join(tmpdir(), `coinit-perm-${runId}-${p.key}.jpg`);
                await ctx.browser?.screenshot(shot).then(() => say(`  screenshot: ${shot}`), () => {});
            } finally {
                await closeAll();
            }
            results.push(result);
            say(`${result.pass ? 'PASS' : 'FAIL'} ${p.n} ${p.key}: ${result.actual}`);
        }
        if (options.officer && !stopping) {
            for (const [n, key, decision, name, expected, check] of [
                [19, 'everyday', 'Approve', 'Officer approves #1 (Everyday)', 'Approved: person account, Checking account with zero balance, banker task, decision stamped',
                    (d) => { assert.deepEqual([d.outcome, d.stage, d.leadStatus, d.personAccount, d.financialType, d.balance, d.bankerTask, d.decisionStamped], ['Approved', 'Approved', 'Approved', true, 'Checking', 0, 1, true]); return 'Approved: person account, Checking account, zero balance, banker task, decision stamped'; }],
                [20, 'savings', 'Refer', 'Officer refers #2 (Savings)', 'Referred: on hold, Under review, no account',
                    (d) => { assert.deepEqual([d.outcome, d.stage, d.leadStatus, d.hasAccount, d.decisionStamped], ['Referred', 'On Hold', 'Under review', false, true]); return 'Referred: on hold, Under review, no account, decision stamped'; }]
            ]) {
                const result = { n, name, expected };
                try {
                    assert.ok(keep[key], 'permutation did not produce an application');
                    result.actual = check(await decide(keep[key], decision));
                    result.pass = true;
                } catch (e) {
                    Object.assign(result, { pass: false, actual: `Check failed: ${sanitise(e.message)}`, bug: sanitise(e.message) });
                }
                extras.push(result);
                say(`${result.pass ? 'PASS' : 'FAIL'} ${n}: ${result.actual}`);
            }
        }
    } finally {
        await closeAll();
        if (!stopping) {
            cleaned = await reportCleanUp(runId);
            rmSync(dir, { recursive: true, force: true });
        }
    }
    if (options.officer) {
        extras.push({ n: 21, name: 'Clean up every record of the run', expected: 'No zzdemo. Lead, form, profile or person account left', actual: cleaned.actual, pass: cleaned.ok });
    }
    const all = [...results, ...extras];
    if (options.officer || options.report) {
        const path = options.report || REPORT;
        const old = existsSync(path) ? readFileSync(path, 'utf8') : '';
        const notes = old.includes(NOTES_MARK) ? old.slice(old.indexOf(NOTES_MARK) + NOTES_MARK.length) : '';
        writeFileSync(path, renderReport({ date: new Date().toISOString().slice(0, 10), site: PAGE, runId, results, extras, notes }));
        say(`Report written: ${path}`);
    }
    return all.every((r) => r.pass);
}

main().then(
    (passed) => (process.exitCode = passed ? 0 : 1),
    (e) => {
        console.error(maskIds(sanitise(e.message)));
        process.exitCode = 1;
    }
);

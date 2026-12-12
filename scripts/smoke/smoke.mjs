// Smoke test of the live CoinIT site, as a guest, with made-up data. See README.md in this folder.
import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { Browser, closeAll } from './browser.mjs';
import { applicant, birthDateFromId, daysAgo, newRunId, parseArgs, sanitise } from './lib.mjs';
import { agentAnswer, application, cleanUp, decide, left, officerView, resetWithThandi, resumeEmail, thandi } from './org.mjs';

const BASE_URL = (process.env.BASE_URL || 'https://test9.my.site.com/coinit').replace(/\/$/, '');
const PAGE = `${BASE_URL}/open-account`;
const REFERENCE = /^CI-\d{4}-\d{6}$/;
const FILE_INPUT = 'input.file-input:not([capture])';

const say = (line) => console.log(line);

async function openPage(browser, url = PAGE) {
    await browser.goto(url);
}

async function reference(browser) {
    const shown = await browser.until('the application reference', `return all('.ref-number').map(clean).find((t) => t);`);
    assert.match(shown, REFERENCE, 'the reference shown');
    return shown;
}

// Screen 1, up to the point where screen 2 is open.
async function aboutYou(browser, who, files) {
    await openPage(browser);
    await browser.click('input[name=saResident][value=Yes]');
    for (const field of ['firstName', 'lastName', 'idNumber', 'email', 'mobile']) {
        await browser.fill(`input[name=${field}]`, who[field]);
    }
    await browser.click('input[name=isWhatsApp][value=No]');
    await browser.chooseFile(FILE_INPUT, files.id);
    await browser.see('Not saved yet.');
    await browser.click('button', 'Next: where you live');
    await browser.see('Where you live', 'h2');
}

async function whereYouLive(browser, who, proof) {
    await browser.allowLocation(new URL(PAGE).origin);
    await browser.click('button', 'Use my current location');
    await browser.click('button', 'Continue');
    await browser.see('Simulated lookup', '.badge');
    for (const field of ['street', 'suburb', 'city', 'postalCode']) {
        await browser.value(`input[name=${field}]`); // waits until the lookup has filled it
    }
    await browser.value('select[name=province]');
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

async function tax(browser) {
    await browser.see('South African tax', 'h2');
    await browser.click('.lookup input[type=checkbox]');
    await browser.click('button', 'Look up my tax number');
    await browser.click('button', 'Yes, this is me');
    await browser.see('Confirmed.', '.ok');
    await browser.click('button', 'Next: foreign tax');
    await browser.see('Foreign tax obligations', 'h2');
    await browser.click('input[name=usPerson][value=No]');
    await browser.click('input[name=elsewhere][value=No]');
    await browser.click('button', 'Next: review');
}

async function reviewAndSubmit(browser, who) {
    await browser.see('Review and declare', 'h2');
    await browser.see('ID document: Saved');
    await browser.see('Proof of address: Saved');
    const review = await browser.pageText();
    assert.ok(!review.includes(who.idNumber), 'the full ID number is on the review');
    assert.ok(review.includes('*********' + who.idNumber.slice(-4)), 'the review shows no masked ID number');
    assert.match(review, /Tax number: \*{6}\d{4}(?!\d)/, 'the review shows no masked tax number');
    await browser.click('.confirm input[type=checkbox]');
    await browser.click('button[type=submit]', 'Submit');
    await browser.see('Application received', 'h2');
    return reference(browser);
}

// Screens 1 to 4, review and submit, then what back office is given for it.
async function fullApplication(who, files, proof) {
    const browser = await Browser.launch();
    files.current = browser;
    await aboutYou(browser, who, files);
    const early = await reference(browser);
    await whereYouLive(browser, who, proof);
    await tax(browser);
    const shown = await reviewAndSubmit(browser, who);
    assert.equal(shown, early, 'the reference changed between screen 1 and submit');
    const record = await application(who.email);
    assert.equal(record.leads, 1, 'Leads for this applicant');
    assert.equal(record.reference, shown, 'the reference in back office');
    assert.equal(record.status, 'Submitted', 'application status');
    assert.equal(record.forms, 1, 'Application Forms for this applicant');
    assert.ok(record.idPhoto && record.proofPhoto, 'back office does not get both photos');
    return { reference: shown, record };
}

// The officer's side, through the Apex the review page and flow call, as the signed-in admin: both photos, the masked ID, the verdict.
async function officerReviews(who) {
    const view = await officerView(who.email);
    assert.equal(view.stage, 'Submitted', 'the form stage before review');
    assert.ok(view.idPhotoBytes > 0 && view.proofPhotoBytes > 0, 'a photo is empty');
    assert.ok(view.idPhotoLink && view.proofPhotoLink, 'the officer page has no link to open both photos');
    assert.equal(view.maskedId, '*********' + who.idNumber.slice(-4), 'the masked ID number');
    assert.equal(view.fullIdOnScreen, false, 'the full ID number is on the officer view');
    return view;
}

async function agentSays(who) {
    const dob = birthDateFromId(who.idNumber);
    const right = await agentAnswer(who.email, dob);
    assert.equal(right.verified, true, 'the agent did not verify email and date of birth');
    assert.ok(!/\d{9,}/.test(right.message), 'the agent answer holds a long number');
    const wrong = await agentAnswer(who.email, dob.replace(/-\d\d$/, '-28'));
    assert.equal(wrong.verified, false, 'the agent verified a wrong date of birth');
    return right.message;
}

const scenarios = {
    async happy(who, files) {
        const { reference, record } = await fullApplication(who, files, files.proof);
        assert.equal(record.addressResult, 'match', 'back-office address check');
        const mail = await resumeEmail(who.email);
        assert.equal(mail.leads, 1, 'one Lead for the resume email check');
        if (mail.switchOn) {
            assert.equal(mail.queued, true, 'the resume email should be queued for the made-up address');
        } else {
            assert.equal(mail.queued, false, 'the switch is off, so no resume email may be queued');
        }
        const mailNote = mail.switchOn ? 'resume email queued' : 'resume email switch off, none queued';
        return `submitted ${reference}, one Application Form, address Match, ${mailNote}`;
    },

    async mismatch(who, files) {
        const { reference, record } = await fullApplication(who, files, files.mismatch);
        assert.equal(record.addressResult, 'mismatch', 'back-office address check');
        const view = await officerReviews(who);
        assert.equal(view.matches, false, 'the panel should not match');
        const d = await decide(who.email, 'Approve');
        assert.equal(d.outcome, 'NotAllowed', 'a mismatch must block approval');
        assert.equal(d.hasAccount, false, 'an account was made despite the mismatch');
        return `submitted ${reference}, back office says Mismatch, approval blocked`;
    },

    async approve(who, files) {
        const { reference } = await fullApplication(who, files, files.proof);
        const view = await officerReviews(who);
        assert.equal(view.matches, true, 'the panel verdict: ' + view.verdict);
        assert.match(await agentSays(who), /our team is checking it/, 'the agent before the decision');
        const d = await decide(who.email, 'Approve');
        assert.equal(d.outcome, 'Approved');
        assert.equal(d.stage, 'Approved');
        assert.equal(d.leadStatus, 'Approved');
        assert.equal(d.lineStatus, 'Approved');
        assert.equal(d.decisionStamped, true, 'who, when and why');
        assert.equal(d.personAccount, true, 'a person account');
        assert.equal(d.businessAccountsWithName, 0, 'a business account was made');
        assert.equal(d.financialAccounts, 1);
        assert.equal(d.financialType, 'Checking', 'Everyday is a Checking account');
        assert.equal(d.balance, 0, 'an opening deposit was invented');
        assert.equal(d.bankerTask, 1, 'the banker task');
        assert.match(await agentSays(who), /is approved/, 'the agent after the decision');
        return `submitted ${reference}, both photos open, approved: person account, Everyday account with zero balance, banker task`;
    },

    // R6: the demo customer can be approved and referred again after each reset. Her records are put back by reset-demo.apex.
    async thandi(who) {
        const before = await thandi();
        assert.equal(before.stage, 'Submitted', 'Thandi starts Submitted (run scripts/apex/reset-demo.apex first)');
        const approved = await thandi('Approve');
        assert.equal(approved.outcome, 'Approved', 'Thandi approved');
        assert.equal(approved.stage, 'Approved');
        assert.ok(approved.financialAccounts > before.financialAccounts, 'her account was not opened');
        await resetWithThandi(who.runId + 'thandi');
        const reset = await thandi();
        assert.deepEqual([reset.stage, reset.lineStatus, reset.financialAccounts, reset.decisionTasks],
            ['Submitted', 'Submitted', before.financialAccounts, before.decisionTasks], 'the reset did not restore Thandi after an approval');
        const referred = await thandi('Refer');
        assert.equal(referred.outcome, 'Referred', 'Thandi referred');
        assert.equal(referred.stage, 'On Hold');
        await resetWithThandi(who.runId + 'thandi');
        const again = await thandi();
        assert.deepEqual([again.stage, again.lineStatus, again.financialAccounts, again.decisionTasks],
            ['Submitted', 'Submitted', before.financialAccounts, before.decisionTasks], 'the reset did not restore Thandi after a referral');
        return 'Thandi Mokoena approved, reset, referred, reset: back to Submitted each time';
    },

    async refer(who, files) {
        const { reference } = await fullApplication(who, files, files.proof);
        await officerReviews(who);
        const d = await decide(who.email, 'Refer');
        assert.equal(d.outcome, 'Referred');
        assert.equal(d.stage, 'On Hold');
        assert.equal(d.leadStatus, 'Under review');
        assert.equal(d.lineStatus, 'Need More Info');
        assert.equal(d.decisionStamped, true, 'who, when and why');
        assert.equal(d.hasAccount, false, 'a referral made an account');
        assert.match(await agentSays(who), /on hold/, 'the agent after the referral');
        return `submitted ${reference}, referred: on hold, Under review, Need More Info, no account`;
    },

    async resume(who, files) {
        let browser = await Browser.launch();
        files.current = browser;
        await aboutYou(browser, who, files);
        const first = await reference(browser);
        const link = await browser.value('.resume-link');
        assert.ok(link.startsWith(`${PAGE}#resume=${first}.`), 'the resume link is not for this page and reference');
        await browser.close();

        // A fresh profile: nothing is remembered, so only the link can bring the application back.
        browser = await Browser.launch();
        files.current = browser;
        await openPage(browser, link);
        await browser.see('Welcome back.');
        await browser.see('Where you live', 'h2');
        assert.equal(await reference(browser), first, 'the reference after resuming');
        // A boolean: a failed assert.equal would print the hash, which holds the resume code.
        assert.ok(await browser.run('return window.location.hash === "";'), 'the secret is still in the address bar');
        await browser.click('button', 'Back');
        await browser.see('Saved: *********' + who.idNumber.slice(-4));
        await browser.see('Your ID photo is saved.');
        assert.equal(await browser.value('input[name=email]'), who.email, 'the saved email');
        return `resumed ${first} on screen 2`;
    }
};

// Made-up "photos": pictures of a blank page with a label, taken by the browser itself.
async function makePhotos(dir) {
    const browser = await Browser.launch();
    try {
        const files = {};
        for (const [key, name, label] of [['id', 'id.jpg', 'Pretend ID document'], ['proof', 'proof.jpg', 'Pretend bill'], ['mismatch', 'mismatch.jpg', 'Pretend bill, wrong address']]) {
            await browser.run('document.body.innerHTML = `<h1 style="font:48px sans-serif">${args.label}</h1>`;', { label });
            files[key] = await browser.screenshot(join(dir, name));
        }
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
        say(`${ok ? 'PASS' : 'FAIL'} cleanup: deleted ${r.leads} Leads, ${r.forms} Application Forms, ${r.personAccounts} person accounts, ${r.financialAccounts} financial accounts, ${r.tasks} tasks; left ${JSON.stringify(rest)}`);
        if (runId === undefined) {
            say(`Thandi Mokoena ${gone.thandi}. zzseed. records kept: ${gone.zzseedLeadsKept} Leads, ${gone.zzseedAccountsKept} Accounts.`);
        }
        return ok;
    } catch (e) {
        say(`FAIL cleanup: ${sanitise(e.message)} Run: node scripts/smoke/smoke.mjs --sweep`);
        return false;
    }
}

async function main() {
    const options = parseArgs(process.argv.slice(2));
    if (options.sweep) {
        return reportCleanUp();
    }
    const runId = newRunId();
    const dir = mkdtempSync(join(tmpdir(), 'coinit-smoke-photos-'));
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

    say(`Smoke run ${runId} on ${PAGE}`);
    let passed = true;
    try {
        const photos = await makePhotos(dir);
        for (const name of options.only) {
            if (stopping) {
                break;
            }
            const files = { ...photos };
            try {
                say(`PASS ${name}: ${await scenarios[name](applicant(runId, name), files)}`);
            } catch (e) {
                passed = false;
                say(`FAIL ${name}: ${sanitise(e.message)}`);
                const shot = join(tmpdir(), `coinit-smoke-${runId}-${name}.jpg`);
                await files.current?.screenshot(shot).then(() => say(`  screenshot: ${shot}`), () => {});
            } finally {
                await closeAll();
            }
        }
    } finally {
        await closeAll();
        if (!stopping) {
            passed = (await reportCleanUp(runId)) && passed;
            rmSync(dir, { recursive: true, force: true });
        }
    }
    return passed;
}

main().then(
    (passed) => (process.exitCode = passed ? 0 : 1),
    (e) => {
        console.error(sanitise(e.message));
        process.exitCode = 1;
    }
);

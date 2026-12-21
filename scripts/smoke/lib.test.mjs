// Run: node --test scripts/smoke/*.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { applicant, birthDateFromId, countChanges, emailPrefix, INVEST, isCaseId, markerFrom, newRunId, sanitise, scrub, daysAgo, parseArgs } from './lib.mjs';
import { resetSource } from './org.mjs';

test('applicant details are made up and carry the run id', () => {
    const a = applicant('abc123', 'happy');
    assert.equal(a.email, 'zzdemo.abc123.happy@example.com');
    assert.equal(a.idNumber, '9004129999085');
    assert.ok(a.email.startsWith(emailPrefix('abc123')));
});

test('cleanup prefix is one run, or every smoke record', () => {
    assert.equal(emailPrefix('abc123'), 'zzdemo.abc123.');
    assert.equal(emailPrefix(), 'zzdemo.');
    assert.throws(() => emailPrefix("x' OR Id != null"));
    assert.throws(() => emailPrefix('%'));
});

test('run ids are safe to put in a query', () => {
    assert.match(newRunId(), /^[a-z0-9]{6,}$/);
});

test('only the debug marker is read from a log, not the echoed source', () => {
    const log = [
        "Execute Anonymous: System.debug(LoggingLevel.ERROR, 'SMOKE:' + x);",
        '12:00:00.0 (1)|USER_DEBUG|[3]|ERROR|SMOKE:{"leads":1}'
    ].join('\n');
    assert.deepEqual(markerFrom(log), { leads: 1 });
    assert.throws(() => markerFrom('USER_INFO|someone@org.test'), /no result/);
});

test('errors are stripped of addresses and links', () => {
    const out = sanitise('Failed for admin@org.test at https://example.my.salesforce.com/secur?sid=00D!abc as zzdemo.a.b@example.com');
    assert.ok(!out.includes('admin@org.test'));
    assert.ok(!out.includes('sid='));
    assert.ok(out.includes('zzdemo.a.b@example.com'));
});

test('daysAgo gives a date input value', () => {
    assert.equal(daysAgo(10, new Date('2026-03-05T12:00:00Z')), '2026-02-23');
});

test('arguments', () => {
    assert.deepEqual(parseArgs([]), { sweep: false, only: ['happy', 'resume', 'mismatch', 'approve', 'refer', 'thandi'] });
    assert.deepEqual(parseArgs(['--only', 'resume']).only, ['resume']);
    assert.equal(parseArgs(['--sweep']).sweep, true);
    assert.throws(() => parseArgs(['--only', 'nope']));
    assert.throws(() => parseArgs(['--onyl', 'happy']));
});

test('invest runs only when asked for', () => {
    assert.deepEqual(parseArgs(['--only', 'invest']).only, ['invest']);
    assert.ok(!parseArgs([]).only.includes('invest'), 'the default run must not sign in as the demo customer');
});

test('scrub hides the password and login name, then sanitises', () => {
    const out = scrub('Login as coinit.customer.00dxx@example.com with Pa55-w0rd! failed for admin@org.test', ['Pa55-w0rd!', 'coinit.customer.00dxx@example.com', '']);
    assert.ok(!out.includes('Pa55-w0rd!'));
    assert.ok(!out.includes('coinit.customer'));
    assert.ok(!out.includes('admin@org.test'));
    assert.equal(scrub('nothing secret', [undefined, '']), 'nothing secret');
});

test('only Case Ids are deleted by the invest cleanup', () => {
    assert.ok(isCaseId('500000000000001'));
    assert.ok(isCaseId('500000000000001AAA'));
    assert.ok(!isCaseId('00Q000000000001AAA'), 'a Lead Id');
    assert.ok(!isCaseId("500000000000001' OR Id != null"));
    assert.ok(!isCaseId(undefined));
});

test('count changes name what moved', () => {
    assert.deepEqual(countChanges({ cases: 3, demoCases: 1 }, { cases: 3, demoCases: 1 }), []);
    assert.deepEqual(countChanges({ cases: 3, demoCases: 1 }, { cases: 4, demoCases: 1 }), ['cases 3 -> 4']);
    assert.deepEqual(countChanges({ cases: 3 }, { cases: 3, tasks: 0 }), ['tasks undefined -> 0']);
});

test('the invest review matches the choices', () => {
    assert.equal(INVEST.subject, `CoinIT demo investment request: ${INVEST.goal}`);
    assert.ok(INVEST.review.some(([k, v]) => k === 'Monthly amount' && v === `R ${INVEST.amount}`));
});

test('resume codes and look-alike example.com addresses are stripped too', () => {
    const code = 'ab'.repeat(32);
    const out = sanitise(`+ '#resume=CI-2026-000000.${code}' for x@example.com.sandbox, a.b@example.com.`);
    assert.ok(!out.includes(code));
    assert.ok(!out.includes('x@example.com.sandbox'));
    assert.ok(out.includes('a.b@example.com'));
});

test('an ID number is masked in anything printed', () => {
    assert.equal(sanitise('failed for 9004129999085 here'), 'failed for *********9085 here');
    assert.ok(!sanitise('x 9004129999085 y 8001015009087').match(/\d{13}/));
});

test('date of birth comes from the ID number, or is null', () => {
    assert.equal(birthDateFromId('9004129999085'), '1990-04-12');
    assert.equal(birthDateFromId('0503159999086', new Date('2026-12-11')), '2005-03-15');
    assert.equal(birthDateFromId('9013129999085'), null);
    assert.equal(birthDateFromId('9002309999085'), null);
    assert.equal(birthDateFromId('12345'), null);
});

test('smoke runs are every scenario', () => {
    assert.deepEqual(parseArgs([]).only, ['happy', 'resume', 'mismatch', 'approve', 'refer', 'thandi']);
    assert.deepEqual(parseArgs(['--only', 'refer']).only, ['refer']);
});

// The reset script must stay safe: these read the file, not the org.
test('reset script is scoped to zzdemo. and never selects or deletes zzseed.', () => {
    const run = resetSource('abc123');
    assert.ok(run.includes("String prefix = 'zzdemo.abc123.';"));
    assert.ok(run.includes('Boolean restoreThandi = false;'), 'a run clean-up must not touch Thandi');
    const all = resetSource();
    assert.ok(all.includes("String prefix = 'zzdemo.';") && all.includes('Boolean restoreThandi = true;'));
    assert.ok(resetSource('abc123', { thandi: true }).includes('Boolean restoreThandi = true;'));
    assert.throws(() => resetSource("x' OR Id != null"));
    // zzseed. appears only as a guard: excluded from every query, counted before and after, and rolled back on any change.
    const code = all.split('\n').filter((l) => !l.trim().startsWith('//')).join('\n');
    assert.ok(code.includes("startsWith('zzseed.')"));
    assert.ok(code.includes('touched zzseed. records'));
    for (const line of code.split('\n').filter((l) => /LIKE :demoLike/.test(l))) {
        assert.ok(/NOT (Person)?Email LIKE :seedLike/.test(line) || /seedLike/.test(line), `unguarded: ${line}`);
    }
    assert.ok(!/delete\s+\[?\s*SELECT[^;]*zzseed/i.test(code));
    assert.ok(!/'zzseed\.[^']*'\s*\)?\s*;\s*delete/i.test(code));
});

test('reset script prints counts only', () => {
    const code = resetSource().split('\n').filter((l) => !l.trim().startsWith('//')).join('\n');
    const debugs = code.split('\n').filter((l) => l.includes('System.debug'));
    assert.equal(debugs.length, 1);
    assert.ok(!/ID_Number__c|Email\b[^L]/.test(code.slice(code.indexOf('System.debug'))), 'the output names no personal field');
});

// ----- permutations -----
import { PERMUTATIONS, NOTES_MARK, maskIds, padTo, parsePermutationArgs, renderReport } from './lib.mjs';

test('there are at least 12 permutations, numbered and keyed once each', () => {
    assert.ok(PERMUTATIONS.length >= 12);
    assert.deepEqual(PERMUTATIONS.map((p) => p.n), PERMUTATIONS.map((_, i) => i + 1));
    assert.equal(new Set(PERMUTATIONS.map((p) => p.key)).size, PERMUTATIONS.length);
    assert.ok(PERMUTATIONS.every((p) => p.name && p.expected));
});

test('permutation arguments', () => {
    assert.equal(parsePermutationArgs([]).only.length, PERMUTATIONS.length);
    assert.equal(parsePermutationArgs([]).officer, true);
    const one = parsePermutationArgs(['--only', 'resume,badid']);
    assert.deepEqual(one.only, ['resume', 'badid']);
    assert.equal(one.officer, false);
    assert.throws(() => parsePermutationArgs(['--only', 'nope']));
    assert.throws(() => parsePermutationArgs(['--bogus']));
});

test('padTo gives an exact length', () => {
    assert.equal(padTo('Zoë Ñandi ', 40).length, 40);
    assert.equal(padTo('ab', 5), 'ababa');
});

test('the report masks IDs, escapes table cells and keeps notes', () => {
    const text = renderReport({
        date: '2026-12-11', site: 'https://x.test/open', runId: 'abc',
        results: [{ n: 1, name: 'A | B', expected: 'ok', actual: 'ID 9004129999085 seen', pass: false, bug: 'bad 8001015009087' }],
        extras: [{ n: 17, name: 'Approve', expected: 'x', actual: 'y', pass: true }],
        notes: 'Fixed in PR 1.'
    });
    assert.ok(!/\d{13}/.test(text));
    assert.ok(text.includes('*********9085'));
    assert.ok(text.includes('A / B'));
    assert.ok(text.includes('| FAIL |') && text.includes('| PASS |'));
    assert.ok(text.includes('Result: 0 of 1 permutations passed'));
    assert.ok(text.includes(NOTES_MARK + '\n\nFixed in PR 1.'));
    assert.equal(maskIds('12345'), '12345');
});

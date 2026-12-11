// Run: node --test scripts/smoke/*.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import { applicant, emailPrefix, markerFrom, newRunId, sanitise, daysAgo, parseArgs } from './lib.mjs';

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
    assert.deepEqual(parseArgs([]), { sweep: false, only: ['happy', 'resume', 'mismatch'] });
    assert.deepEqual(parseArgs(['--only', 'resume']).only, ['resume']);
    assert.equal(parseArgs(['--sweep']).sweep, true);
    assert.throws(() => parseArgs(['--only', 'nope']));
    assert.throws(() => parseArgs(['--onyl', 'happy']));
});

test('resume codes and look-alike example.com addresses are stripped too', () => {
    const code = 'ab'.repeat(32);
    const out = sanitise(`+ '#resume=CI-2026-000000.${code}' for x@example.com.sandbox, a.b@example.com.`);
    assert.ok(!out.includes(code));
    assert.ok(!out.includes('x@example.com.sandbox'));
    assert.ok(out.includes('a.b@example.com'));
});

// What the smoke test reads and deletes in the org, as anonymous Apex. Raw sf output is never printed:
// it names the org user. Only the marker line and sanitised errors come out.
import { execFile } from 'node:child_process';
import { existsSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { join } from 'node:path';
import { emailPrefix, markerFrom, sanitise } from './lib.mjs';

const ORG = process.env.SF_ORG || 'fsc-demo';

function sf() {
    const local = join(homedir(), '.local', 'bin', 'sf');
    return process.env.SF || (existsSync(local) ? local : 'sf');
}

async function apex(source) {
    const dir = mkdtempSync(join(tmpdir(), 'coinit-smoke-apex-'));
    try {
        const file = join(dir, 'run.apex');
        writeFileSync(file, source);
        const out = await new Promise((resolve) => {
            execFile(sf(), ['apex', 'run', '-f', file, '--json', '-o', ORG],
                { maxBuffer: 20 * 1024 * 1024, timeout: 120000, env: { ...process.env, SF_DISABLE_TELEMETRY: 'true' } },
                (error, stdout) => resolve(stdout));
        });
        let json;
        try {
            json = JSON.parse(out);
        } catch (e) {
            throw new Error('The sf command gave no readable answer.');
        }
        const result = json.result || json.data || {};
        if (json.status !== 0 || result.success === false) {
            throw new Error(`Apex failed: ${sanitise(result.compileProblem || result.exceptionMessage || json.message || 'unknown error')}`);
        }
        return markerFrom(result.logs);
    } finally {
        rmSync(dir, { recursive: true, force: true });
    }
}

const quoted = (text) => `'${text.replace(/\\/g, '\\\\').replace(/'/g, "\\'")}'`;

/** The application for one smoke email, with what the back-office ID check panel is given for it. */
export function application(email) {
    if (!email.startsWith(emailPrefix()) || !email.endsWith('@example.com')) {
        throw new Error('Not a smoke test email.');
    }
    return apex(`
        List<Lead> leads = [SELECT Id, Application_Status__c, Application_Ref__c FROM Lead WHERE Email = ${quoted(email)}];
        List<ApplicationForm> forms = [SELECT Id FROM ApplicationForm WHERE LeadId IN :leads];
        Map<String, Object> out = new Map<String, Object>{ 'leads' => leads.size(), 'forms' => forms.size() };
        if (leads.size() == 1) {
            out.put('status', leads[0].Application_Status__c);
            out.put('reference', leads[0].Application_Ref__c);
        }
        if (forms.size() == 1) {
            CoinitIdCheckController.View v = CoinitIdCheckController.getView(forms[0].Id);
            out.put('addressResult', v.addressResult);
            out.put('idPhoto', v.photoUrl != null);
            out.put('proofPhoto', v.proofUrl != null);
        }
        System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(out));
    `);
}

/** Deletes the Application Forms and Leads of one run, or of every run when no run id is given. */
export function cleanUp(runId) {
    return apex(`
        String pattern = ${quoted(emailPrefix(runId) + '%@example.com')};
        List<Lead> leads = [SELECT Id FROM Lead WHERE Email LIKE :pattern AND IsConverted = false LIMIT 500];
        Set<Id> leadIds = new Map<Id, Lead>(leads).keySet();
        List<ApplicationForm> forms = [SELECT Id FROM ApplicationForm WHERE LeadId IN :leadIds];
        delete forms;
        delete leads;
        System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(new Map<String, Object>{
            'leads' => leads.size(),
            'forms' => forms.size(),
            'leadsLeft' => [SELECT COUNT() FROM Lead WHERE Email LIKE :pattern],
            'formsLeft' => [SELECT COUNT() FROM ApplicationForm WHERE LeadId IN :leadIds]
        }));
    `);
}

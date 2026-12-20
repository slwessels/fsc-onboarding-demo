// What the smoke test reads and deletes in the org, as anonymous Apex. Raw sf output is never printed:
// it names the org user. Only the marker line and sanitised errors come out.
import { execFile } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { emailPrefix, INVEST, isCaseId, markerFrom, sanitise } from './lib.mjs';

const ORG = process.env.SF_ORG || 'fsc-demo';
const RESET_FILE = join(dirname(fileURLToPath(import.meta.url)), '..', 'apex', 'reset-demo.apex');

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
    checkEmail(email);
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

/** Whether the resume email switch is on, and whether an email was queued for this made-up address (the Lead's stamp is set when one is queued). */
export function resumeEmail(email) {
    checkEmail(email);
    return apex(`
        Coinit_Switch__c config = Coinit_Switch__c.getOrgDefaults();
        List<Lead> leads = [SELECT Resume_Email_At__c FROM Lead WHERE Email = ${quoted(email)}];
        System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(new Map<String, Object>{
            'switchOn' => config != null && config.Email_Resume_Link__c == true,
            'leads' => leads.size(),
            'queued' => leads.size() == 1 && leads[0].Resume_Email_At__c != null
        }));
    `);
}

/** What the officer is given for one application: both photos, the masked ID, the panel verdict. No ID number is read out. */
export function officerView(email) {
    checkEmail(email);
    return apex(`
        Lead l = [SELECT Id, ID_Number__c FROM Lead WHERE Email = ${quoted(email)} LIMIT 1];
        ApplicationForm f = [SELECT Id, Stage FROM ApplicationForm WHERE LeadId = :l.Id LIMIT 1];
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(f.Id);
        Map<String, Integer> sizes = new Map<String, Integer>();
        for (Attachment a : [SELECT Description, BodyLength FROM Attachment WHERE ParentId = :l.Id]) {
            sizes.put(a.Description, a.BodyLength);
        }
        Boolean idShown = false;
        for (CoinitIdCheckController.Row r : v.rows) {
            idShown = idShown || (r.given != null && r.given.contains(l.ID_Number__c)) || (r.official != null && r.official.contains(l.ID_Number__c));
        }
        System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(new Map<String, Object>{
            'stage' => f.Stage, 'maskedId' => v.maskedId, 'fullIdOnScreen' => idShown || (v.applicant + v.verdict + v.typedAddress).contains(l.ID_Number__c),
            'idPhotoBytes' => sizes.get('ID document'), 'proofPhotoBytes' => sizes.get('Proof of address'),
            'idPhotoLink' => v.photoUrl != null, 'proofPhotoLink' => v.proofUrl != null, 'proofPdf' => v.proofIsPdf, 'idPdf' => v.photoIsPdf,
            'verdict' => v.verdict, 'matches' => v.matches, 'addressResult' => v.addressResult
        }));
    `);
}

/** Approves or refers one smoke application as the logged-in officer (the Apex the review flow calls), then reads what it left behind. */
export function decide(email, decision) {
    checkEmail(email);
    if (!['Approve', 'Refer'].includes(decision)) {
        throw new Error('Approve or Refer only.');
    }
    return apex(`
        Lead l = [SELECT Id FROM Lead WHERE Email = ${quoted(email)} LIMIT 1];
        ApplicationForm f = [SELECT Id FROM ApplicationForm WHERE LeadId = :l.Id LIMIT 1];
        CoinitDecision.Response r = CoinitDecision.run(f.Id, ${quoted(decision)}, 'Smoke test, made-up application');
        Map<String, Object> out = new Map<String, Object>{ 'outcome' => r.outcome };
        ApplicationForm after = [SELECT Stage, AccountId FROM ApplicationForm WHERE Id = :f.Id];
        Lead al = [SELECT Application_Status__c, Decision_By__c, Decision_Date__c, Decision_Reason__c FROM Lead WHERE Id = :l.Id];
        out.put('stage', after.Stage);
        out.put('leadStatus', al.Application_Status__c);
        out.put('decisionStamped', al.Decision_By__c != null && al.Decision_Date__c != null && al.Decision_Reason__c != null);
        out.put('lineStatus', [SELECT ApplicantVisibleStatus FROM ApplicationFormProduct WHERE ApplicationFormId = :f.Id LIMIT 1].ApplicantVisibleStatus);
        out.put('hasAccount', after.AccountId != null);
        if (after.AccountId != null) {
            Account a = [SELECT IsPersonAccount, Name FROM Account WHERE Id = :after.AccountId];
            out.put('personAccount', a.IsPersonAccount);
            out.put('businessAccountsWithName', [SELECT COUNT() FROM Account WHERE IsPersonAccount = false AND Name = :a.Name]);
            List<FinancialAccountParty> fp = [SELECT FinancialAccount.Type, FinancialAccount.FinancialAccountNumber, FinancialAccountId FROM FinancialAccountParty WHERE AccountId = :a.Id];
            out.put('financialAccounts', fp.size());
            if (fp.size() == 1) {
                out.put('financialType', fp[0].FinancialAccount.Type);
                out.put('balance', [SELECT Amount FROM FinancialAccountBalance WHERE FinancialAccountId = :fp[0].FinancialAccountId LIMIT 1].Amount);
            }
            out.put('bankerTask', [SELECT COUNT() FROM Task WHERE WhatId = :a.Id AND Subject LIKE 'Offer an investment product%']);
        }
        System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(out));
    `);
}

/** The agent flow's answer for an email and date of birth (derived from the ID number, as the site's flow does). */
export function agentAnswer(email, dateOfBirth) {
    checkEmail(email);
    if (!/^\d{4}-\d{2}-\d{2}$/.test(dateOfBirth)) {
        throw new Error('Date of birth is YYYY-MM-DD.');
    }
    return apex(`
        Flow.Interview i = Flow.Interview.createInterview('CoinIT_Application_Status', new Map<String, Object>{
            'email' => ${quoted(email)}, 'dateOfBirth' => Date.valueOf(${quoted(dateOfBirth)}) });
        i.start();
        System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(new Map<String, Object>{
            'verified' => i.getVariableValue('verified'), 'message' => i.getVariableValue('statusMessage') }));
    `);
}

function checkEmail(email) {
    if (!email.startsWith(emailPrefix()) || !email.endsWith('@example.com')) {
        throw new Error('Not a smoke test email.');
    }
}

/**
 * Runs scripts/apex/reset-demo.apex, the same file an operator runs, scoped to one run (Thandi is left alone), or to every
 * zzdemo. record with Thandi restored when no run id is given.
 */
export function cleanUp(runId) {
    return apex(resetSource(runId));
}

/** The reset script for this run's records, plus Thandi: what an operator gets when running it. */
export function resetWithThandi(runId) {
    return apex(resetSource(runId, { thandi: true }));
}

/** Thandi Mokoena (the demo customer who has an account and a form): decide on her form, or just read her state. */
export function thandi(decision) {
    if (decision !== undefined && !['Approve', 'Refer'].includes(decision)) {
        throw new Error('Approve or Refer only.');
    }
    return apex(`
        Account a = [SELECT Id FROM Account WHERE IsPersonAccount = true AND PersonEmail = 'thandi.mokoena@example.com' LIMIT 1];
        ApplicationForm f = [SELECT Id, Name FROM ApplicationForm WHERE AccountId = :a.Id AND LeadId = null AND UsageType = 'DepositOrigination' LIMIT 1];
        Map<String, Object> out = new Map<String, Object>();
        ${decision === undefined ? '' : `out.put('outcome', CoinitDecision.run(f.Id, ${quoted(decision)}, 'Smoke test, made-up reason').outcome);`}
        out.put('stage', [SELECT Stage FROM ApplicationForm WHERE Id = :f.Id].Stage);
        out.put('lineStatus', [SELECT ApplicantVisibleStatus FROM ApplicationFormProduct WHERE ApplicationFormId = :f.Id LIMIT 1].ApplicantVisibleStatus);
        out.put('financialAccounts', [SELECT COUNT() FROM FinancialAccountParty WHERE AccountId = :a.Id]);
        out.put('decisionTasks', [SELECT COUNT() FROM Task WHERE (WhatId = :f.Id OR WhatId = :a.Id) AND (Subject LIKE 'KYC decision:%' OR Subject LIKE 'Offer an investment product%')]);
        System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(out));
    `);
}

export function resetSource(runId, { thandi = runId === undefined, file = RESET_FILE } = {}) {
    let source = readFileSync(file, 'utf8');
    const prefixLine = "String prefix = 'zzdemo.';";
    const restoreLine = 'Boolean restoreThandi = true;';
    if (!source.includes(prefixLine) || !source.includes(restoreLine)) {
        throw new Error('The reset script no longer has its prefix and restore lines.');
    }
    if (runId !== undefined) {
        source = source.replace(prefixLine, `String prefix = ${quoted(emailPrefix(runId))};`).replace(restoreLine, `Boolean restoreThandi = ${thandi};`);
    }
    return source;
}

/** What is still there for a run (or for every smoke record): a clean-up that deleted nothing must not look like a pass. */
export function left(runId) {
    return apex(`
        String pattern = ${quoted(emailPrefix(runId) + '%')};
        List<Lead> leads = [SELECT Id FROM Lead WHERE Email LIKE :pattern];
        System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(new Map<String, Object>{
            'leads' => leads.size(),
            'forms' => [SELECT COUNT() FROM ApplicationForm WHERE LeadId IN :leads],
            'profiles' => [SELECT COUNT() FROM PartyProfile WHERE PrimaryEmail LIKE :pattern],
            'personAccounts' => [SELECT COUNT() FROM Account WHERE PersonEmail LIKE :pattern]
        }));
    `);
}

/** Everything that landed for one email, as the admin sees it. The ID number is masked here, so it is never read out. */
export function landed(email) {
    checkEmail(email);
    return apex(`
        List<Lead> leads = [SELECT Id, Status, Application_Status__c, Application_Ref__c, Application_Account_Type__c, Is_WhatsApp__c,
            WhatsApp_Consent__c, WhatsApp_Consent_At__c, US_Person__c, Tax_Review_Required__c, Tax_Residencies__c, FirstName, LastName,
            ID_Number__c, Application_Step__c, Description, Possible_Duplicate__c, Duplicate_Of__c FROM Lead WHERE Email = ${quoted(email)} ORDER BY CreatedDate];
        List<Map<String, Object>> out = new List<Map<String, Object>>();
        for (Lead l : leads) {
            Map<String, Object> m = new Map<String, Object>{
                'status' => l.Status, 'appStatus' => l.Application_Status__c, 'reference' => l.Application_Ref__c,
                'accountType' => l.Application_Account_Type__c, 'isWhatsApp' => l.Is_WhatsApp__c, 'consent' => l.WhatsApp_Consent__c,
                'consentAt' => l.WhatsApp_Consent_At__c != null, 'usPerson' => l.US_Person__c, 'taxReview' => l.Tax_Review_Required__c,
                'tax' => l.Tax_Residencies__c == null ? null : l.Tax_Residencies__c.left(300), 'maskedId' => CoinitIdNumber.mask(l.ID_Number__c),
                'step' => l.Application_Step__c, 'waiting' => l.Description != null && l.Description.contains('waiting list'),
                'firstLength' => l.FirstName == null ? 0 : l.FirstName.length(), 'lastLength' => l.LastName == null ? 0 : l.LastName.length(),
                'firstSha' => EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', Blob.valueOf(l.FirstName == null ? '' : l.FirstName))),
                'lastSha' => EncodingUtil.convertToHex(Crypto.generateDigest('SHA-256', Blob.valueOf(l.LastName == null ? '' : l.LastName))),
                'forms' => [SELECT COUNT() FROM ApplicationForm WHERE LeadId = :l.Id],
                'photos' => [SELECT COUNT() FROM Attachment WHERE ParentId = :l.Id],
                'pdfs' => [SELECT COUNT() FROM Attachment WHERE ParentId = :l.Id AND ContentType = 'application/pdf'],
                'possibleDuplicate' => l.Possible_Duplicate__c, 'duplicateOf' => l.Duplicate_Of__c
            };
            out.add(m);
        }
        System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(new Map<String, Object>{ 'leads' => out }));
    `);
}

// ---------- invest walk: the demo customer Thandi Demo (scripts/2-demo-customer.apex) ----------

const DEMO_USER = `
    String demoUsername = 'coinit.customer.' + UserInfo.getOrganizationId().toLowerCase() + '@example.com';
    List<User> demoUsers = [SELECT Id FROM User WHERE Username = :demoUsername AND IsActive = true];
    Id demoId = demoUsers.isEmpty() ? null : demoUsers[0].Id;`;

/** The demo customer's login name. Held in memory only and typed into the login page: never printed. */
export async function demoLogin() {
    const out = await apex(`${DEMO_USER}
        System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(new Map<String, Object>{ 'username' => demoId == null ? null : demoUsername }));
    `);
    if (!out.username) {
        throw new Error('The demo customer user is missing or inactive (scripts/2-demo-customer.apex).');
    }
    return out.username;
}

/** Org time now, and the counts the invest walk must leave as it found them. */
export function investCounts() {
    return apex(`${DEMO_USER}
        List<Case> mine = [SELECT Id FROM Case WHERE CreatedById = :demoId];
        System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(new Map<String, Object>{
            'now' => System.now().getTime(),
            'counts' => new Map<String, Object>{
                'cases' => [SELECT COUNT() FROM Case],
                'demoCustomerCases' => mine.size(),
                'tasksOnThoseCases' => [SELECT COUNT() FROM Task WHERE WhatId IN :mine],
                'emailsOnThoseCases' => [SELECT COUNT() FROM EmailMessage WHERE ParentId IN :mine]
            }
        }));
    `);
}

/** Investment request Cases the demo customer made since `since` (org time, ms): what this run made. */
export function investCases(since) {
    return apex(`${DEMO_USER}
        Datetime since = Datetime.newInstance(${Number(since)}L);
        List<Map<String, Object>> out = new List<Map<String, Object>>();
        for (Case c : [SELECT Id, Subject, Description, Origin, Source_of_Funds__c, Source_of_Funds_Detail__c, SARS_Consent__c,
                SARS_Consent_Answered_At__c, PEP_Self__c, PEP_Associate__c, PEP_Details__c, Enhanced_Review_Required__c
                FROM Case WHERE CreatedById = :demoId AND CreatedDate >= :since AND Subject LIKE 'CoinIT demo investment request:%' ORDER BY CreatedDate]) {
            out.add(new Map<String, Object>{
                'id' => c.Id, 'subject' => c.Subject, 'description' => c.Description, 'origin' => c.Origin,
                'source' => c.Source_of_Funds__c, 'sourceDetail' => c.Source_of_Funds_Detail__c, 'sarsConsent' => c.SARS_Consent__c,
                'sarsAnsweredAt' => c.SARS_Consent_Answered_At__c != null, 'pepSelf' => c.PEP_Self__c, 'pepAssociate' => c.PEP_Associate__c,
                'pepDetails' => c.PEP_Details__c, 'enhancedReview' => c.Enhanced_Review_Required__c
            });
        }
        System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(new Map<String, Object>{ 'cases' => out }));
    `);
}

/**
 * Deletes one Case by Id, only if the org agrees it is this run's: made by the demo customer, at or after `since`,
 * with the investment request subject. Nothing else is deleted.
 */
export function deleteInvestCase(id, since) {
    if (!isCaseId(id)) {
        throw new Error('Not a Case Id.');
    }
    return apex(`${DEMO_USER}
        Datetime since = Datetime.newInstance(${Number(since)}L);
        Case c = [SELECT Id, CreatedById, CreatedDate, Subject FROM Case WHERE Id = ${quoted(id)}];
        if (demoId == null || c.CreatedById != demoId || c.CreatedDate < since || c.Subject == null || !c.Subject.startsWith(${quoted(INVEST.subject.replace(/: .*$/, ': '))})) {
            throw new IllegalArgumentException('This Case is not from this invest run: not deleted.');
        }
        delete c;
        System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(new Map<String, Object>{ 'deleted' => 1 }));
    `);
}

// Reset the CoinIT demo (made-up data only). Run: sf apex run -f scripts/apex/reset-demo.apex -o fsc-demo
//
// 1. Removes demo TEST applications: every Lead whose email starts with the prefix below (zzdemo.), and what they made:
//    Application Form, product line, party profile and its sample identity, screening and risk records, the person Account an
//    approval made, its financial accounts (parties, balances) and every task on those records.
// 2. Restores the demo customer Thandi Mokoena so she can be approved or referred again.
//
// It NEVER touches a record whose email starts with zzseed. (report data seeded by another job): the script stops and rolls
// back everything if the number of zzseed. Leads or Accounts changes. It prints counts only, never names, emails or ID numbers.
// Set dryRun to true to count without deleting. The smoke test runs this same file with the prefix of its own run.
String prefix = 'zzdemo.';
Boolean restoreThandi = true;
Boolean dryRun = false;

if (!prefix.startsWith('zzdemo.') || prefix.startsWith('zzseed.')) {
    throw new SecurityException('Only the zzdemo. prefix can be reset.');
}
String demoLike = prefix + '%';
String seedLike = 'zzseed.%';
Integer seedLeads = [SELECT COUNT() FROM Lead WHERE Email LIKE :seedLike];
Integer seedAccounts = [SELECT COUNT() FROM Account WHERE PersonEmail LIKE :seedLike];

// ---- 1. Demo test applications -------------------------------------------------------------------------------------
List<Lead> leads = [SELECT Id FROM Lead WHERE Email LIKE :demoLike AND (NOT Email LIKE :seedLike) AND IsConverted = false];
Set<Id> leadIds = new Map<Id, Lead>(leads).keySet();
List<ApplicationForm> forms = [SELECT Id, AccountId FROM ApplicationForm WHERE LeadId IN :leadIds];
Set<Id> formIds = new Map<Id, ApplicationForm>(forms).keySet();

// Accounts: only person accounts whose own email starts with the prefix (never a form's account on trust, e.g. Thandi's).
Set<Id> accountIds = new Set<Id>();
for (ApplicationForm f : forms) {
    if (f.AccountId != null) {
        accountIds.add(f.AccountId);
    }
}
for (PartyProfile p : [SELECT AccountId FROM PartyProfile WHERE LeadId IN :leadIds AND AccountId != null]) {
    accountIds.add(p.AccountId);
}
List<Account> accounts = [SELECT Id FROM Account WHERE IsPersonAccount = true AND PersonEmail LIKE :demoLike AND (NOT PersonEmail LIKE :seedLike)
    AND Id IN :accountIds];
accountIds = new Map<Id, Account>(accounts).keySet();

List<PartyProfile> profiles = [SELECT Id FROM PartyProfile WHERE LeadId IN :leadIds OR AccountId IN :accountIds];
Set<Id> profileIds = new Map<Id, PartyProfile>(profiles).keySet();
List<PartyIdentityVerification> ids = [SELECT Id FROM PartyIdentityVerification WHERE PartyProfileId IN :profileIds];
List<PartyScreeningSummary> screens = [SELECT Id FROM PartyScreeningSummary WHERE PartyProfileId IN :profileIds];
List<PartyProfileRisk> risks = [SELECT Id FROM PartyProfileRisk WHERE PartyProfileId IN :profileIds];
List<ApplicationFormProduct> lines = [SELECT Id FROM ApplicationFormProduct WHERE ApplicationFormId IN :formIds];

List<FinancialAccountParty> parties = [SELECT Id, FinancialAccountId FROM FinancialAccountParty WHERE AccountId IN :accountIds];
Set<Id> faIds = new Set<Id>();
for (FinancialAccountParty p : parties) {
    faIds.add(p.FinancialAccountId);
}
List<FinancialAccountBalance> balances = [SELECT Id FROM FinancialAccountBalance WHERE FinancialAccountId IN :faIds];
List<FinancialAccount> fas = [SELECT Id FROM FinancialAccount WHERE Id IN :faIds];

Set<Id> taskParents = new Set<Id>();
taskParents.addAll(formIds);
taskParents.addAll(accountIds);
taskParents.addAll(leadIds);
List<Task> tasks = [SELECT Id FROM Task WHERE WhatId IN :taskParents];

Map<String, Integer> removed = new Map<String, Integer>{
    'leads' => leads.size(), 'forms' => forms.size(), 'formProducts' => lines.size(), 'profiles' => profiles.size(),
    'checks' => ids.size() + screens.size() + risks.size(), 'personAccounts' => accounts.size(),
    'financialAccounts' => fas.size(), 'tasks' => tasks.size()
};
if (!dryRun) {
    delete tasks;
    delete balances;
    delete parties;
    delete fas;
    delete ids;
    delete screens;
    delete risks;
    delete lines;
    delete profiles;
    delete forms;
    delete accounts;
    delete leads; // the photos (Attachments) go with their Lead
}

// ---- 2. Thandi Mokoena ---------------------------------------------------------------------------------------------
String thandi = 'not restored';
if (restoreThandi) {
    List<Account> t = [SELECT Id FROM Account WHERE IsPersonAccount = true AND PersonEmail = 'thandi.mokoena@example.com' LIMIT 1];
    if (t.isEmpty()) {
        thandi = 'not found';
    } else {
        List<ApplicationForm> tf = [SELECT Id, Name FROM ApplicationForm WHERE AccountId = :t[0].Id AND LeadId = null AND UsageType = 'DepositOrigination'];
        Set<Id> tfIds = new Map<Id, ApplicationForm>(tf).keySet();
        Set<String> numbers = new Set<String>();
        for (ApplicationForm f : tf) {
            numbers.add('EVD-' + f.Name);
            numbers.add('SAV-' + f.Name);
        }
        // Only the financial accounts a decision numbered after her form, and only if she owns them.
        List<FinancialAccountParty> tp = [SELECT Id, FinancialAccountId FROM FinancialAccountParty
            WHERE AccountId = :t[0].Id AND FinancialAccount.FinancialAccountNumber IN :numbers];
        Set<Id> tfa = new Set<Id>();
        for (FinancialAccountParty p : tp) {
            tfa.add(p.FinancialAccountId);
        }
        List<Task> tt = [SELECT Id FROM Task WHERE (WhatId IN :tfIds OR WhatId = :t[0].Id)
            AND (Subject LIKE 'KYC decision:%' OR Subject LIKE 'Offer an investment product to%')];
        if (!dryRun) {
            delete tt;
            delete [SELECT Id FROM FinancialAccountBalance WHERE FinancialAccountId IN :tfa];
            delete tp;
            delete [SELECT Id FROM FinancialAccount WHERE Id IN :tfa];
            List<ApplicationForm> upd = new List<ApplicationForm>();
            for (ApplicationForm f : tf) {
                upd.add(new ApplicationForm(Id = f.Id, Stage = 'Submitted', CompletionDate = null));
            }
            update upd;
            List<ApplicationFormProduct> tl = [SELECT Id FROM ApplicationFormProduct WHERE ApplicationFormId IN :tfIds];
            for (ApplicationFormProduct l : tl) {
                l.ApplicantVisibleStatus = 'Submitted';
            }
            update tl;
            List<PartyProfile> pp = [SELECT Id FROM PartyProfile WHERE AccountId = :t[0].Id];
            for (PartyProfile p : pp) {
                p.Stage = 'Approval';
                p.ReviewDecision = null;
            }
            update pp;
        }
        thandi = 'restored (' + tf.size() + ' form, ' + tfa.size() + ' financial accounts and ' + tt.size() + ' decision tasks removed)';
    }
}

// ---- Safety net: seeded report data must be exactly as it was ------------------------------------------------------
if ([SELECT COUNT() FROM Lead WHERE Email LIKE :seedLike] != seedLeads
    || [SELECT COUNT() FROM Account WHERE PersonEmail LIKE :seedLike] != seedAccounts) {
    throw new DmlException('The reset touched zzseed. records. Everything was rolled back.');
}
System.debug(LoggingLevel.ERROR, 'SMOKE:' + JSON.serialize(new Map<String, Object>{
    'dryRun' => dryRun, 'removed' => removed, 'thandi' => thandi, 'zzseedLeadsKept' => seedLeads, 'zzseedAccountsKept' => seedAccounts
}));

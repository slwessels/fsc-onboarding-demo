/**
 * Made-up customers for the Ready to invest tab. Run: scripts/11-seed-ready-to-invest.apex. Remove: scripts/12-remove-ready-to-invest.apex.
 * Only person accounts whose email starts zzdemo.ready. (and their forms, Cases and financial accounts) are made or deleted.
 * Leads, zzseed. rows, Thandi Demo and the test applications AF-00000965 and CI-2026-510400 are never touched.
 * Dates are relative to today, so the day counts are the same on every run.
 */
public without sharing class CoinitReadySeed {
    public static final String PREFIX = 'zzdemo.ready.';
    public static final String FA_PREFIX = 'ZZRDY-';

    // first name, approved days ago (-1 = not approved), investing, last activity days ago (-1 = none), channel, open case, closed case
    private static final List<List<Object>> PEOPLE = new List<List<Object>>{
        new List<Object>{ 'Naledi', 41, false, 3, 'App', false, false },
        new List<Object>{ 'Kabelo', 33, false, 5, 'Web', false, false },
        new List<Object>{ 'Zanele', 26, false, 1, 'App', true, false },
        new List<Object>{ 'Johan', 19, false, -1, null, false, true },
        new List<Object>{ 'Anika', 12, false, 9, 'Web', true, false },
        new List<Object>{ 'Sizwe', 6, false, 0, 'App', false, false },
        new List<Object>{ 'Lindiwe', 2, false, -1, null, false, false },
        new List<Object>{ 'Mpho', 50, true, 2, 'App', true, false },
        new List<Object>{ 'Busisiwe', -1, false, 4, 'Web', false, false }
    };

    public static Integer run() {
        clear();
        Id rt = [SELECT Id FROM RecordType WHERE SobjectType = 'Account' AND IsPersonType = true AND IsActive = true LIMIT 1].Id;
        Date today = Date.today();
        DateTime now = System.now();
        List<Account> accounts = new List<Account>();
        for (Integer i = 0; i < PEOPLE.size(); i++) {
            List<Object> p = PEOPLE[i];
            Integer act = (Integer) p[3];
            accounts.add(new Account(RecordTypeId = rt, FirstName = (String) p[0], LastName = 'Demo', PersonEmail = PREFIX + pad(i + 1) + '@example.com',
                Last_Activity_At__c = act < 0 ? null : now.addDays(-act), Last_Activity_Channel__c = act < 0 ? null : (String) p[4]));
        }
        insert accounts;
        List<ApplicationForm> forms = new List<ApplicationForm>();
        List<Case> cases = new List<Case>();
        List<FinancialAccount> fas = new List<FinancialAccount>();
        List<Integer> faOwner = new List<Integer>();
        for (Integer i = 0; i < PEOPLE.size(); i++) {
            List<Object> p = PEOPLE[i];
            Integer ago = (Integer) p[1];
            Boolean approved = ago >= 0;
            forms.add(new ApplicationForm(UsageType = 'DepositOrigination', Title = 'Demo application ' + p[0], AccountId = accounts[i].Id,
                Stage = approved ? 'Approved' : 'Submitted', Application_Ref__c = 'CI-2026-9100' + pad(i + 1),
                SubmissionDate = today.addDays(-(approved ? ago + 2 : 3)), CompletionDate = approved ? today.addDays(-ago) : null));
            if ((Boolean) p[5]) {
                cases.add(new Case(AccountId = accounts[i].Id, Subject = 'Demo service issue: card or login query', Status = 'New', Origin = 'Phone'));
            }
            if ((Boolean) p[6]) {
                cases.add(new Case(AccountId = accounts[i].Id, Subject = 'Demo service issue (resolved)', Status = 'Closed', Origin = 'Phone'));
            }
            if ((Boolean) p[2]) {
                fas.add(new FinancialAccount(Name = 'Demo Investment - ' + p[0], FinancialAccountNumber = FA_PREFIX + pad(i + 1),
                    Type = 'Investment Account', Status = 'Active', OpeningDate = today.addDays(-10)));
                faOwner.add(i);
            }
        }
        insert forms;
        insert cases;
        insert fas;
        List<FinancialAccountParty> parties = new List<FinancialAccountParty>();
        for (Integer j = 0; j < fas.size(); j++) {
            parties.add(new FinancialAccountParty(AccountId = accounts[faOwner[j]].Id, FinancialAccountId = fas[j].Id, Role = 'Owner'));
        }
        insert parties;
        return accounts.size();
    }

    /** Deletes only the demo set. Safe to run when there is nothing to delete. */
    public static void clear() {
        String emailLike = PREFIX + '%';
        String faLike = FA_PREFIX + '%';
        List<Account> accounts = [SELECT Id, PersonEmail FROM Account WHERE IsPersonAccount = true AND PersonEmail LIKE :emailLike];
        for (Account a : accounts) {
            if (a.PersonEmail == null || !a.PersonEmail.startsWith(PREFIX)) {
                throw new SecurityException('Refusing to delete an account outside the demo prefix.');
            }
        }
        Set<Id> ids = new Map<Id, Account>(accounts).keySet();
        if (ids.isEmpty()) {
            return;
        }
        Set<Id> faIds = new Set<Id>();
        List<FinancialAccountParty> parties = [SELECT Id, FinancialAccountId FROM FinancialAccountParty WHERE AccountId IN :ids];
        for (FinancialAccountParty p : parties) {
            faIds.add(p.FinancialAccountId);
        }
        delete [SELECT Id FROM Case WHERE AccountId IN :ids];
        delete [SELECT Id FROM ApplicationForm WHERE AccountId IN :ids];
        delete parties;
        delete [SELECT Id FROM FinancialAccountBalance WHERE FinancialAccountId IN :faIds];
        delete [SELECT Id FROM FinancialAccount WHERE Id IN :faIds AND FinancialAccountNumber LIKE :faLike];
        delete accounts;
    }

    private static String pad(Integer n) {
        return n < 10 ? '0' + n : String.valueOf(n);
    }
}

/** Feeds the Ready to invest tab: approved customers with no active investment account, longest wait first. Read-only, runs as the signed-in user. */
public with sharing class CoinitReadyToInvest {
    public static final String INVESTMENT_TYPE = 'Investment Account';
    public static final String REQUEST_SUBJECT = 'CoinIT demo investment request%';

    public class Row {
        @AuraEnabled public Id accountId;
        @AuraEnabled public String name;
        @AuraEnabled public String reference;
        @AuraEnabled public Date approvedOn;
        @AuraEnabled public Integer daysSince;
        @AuraEnabled public String lastActivity;
        @AuraEnabled public Boolean hasIssue = false;
        @AuraEnabled public String caseNumber;
    }

    public class View {
        @AuraEnabled public Integer ready = 0;
        @AuraEnabled public Integer withIssue = 0;
        @AuraEnabled public Integer longestWait = 0;
        @AuraEnabled public List<Row> rows = new List<Row>();
    }

    @TestVisible
    private static String activityText(DateTime at, String channel, Date today) {
        if (at == null) {
            return 'None held';
        }
        Integer days = at.date().daysBetween(today);
        String ago = days <= 0 ? 'today' : days == 1 ? '1 day ago' : days + ' days ago';
        return (String.isBlank(channel) ? 'Activity' : channel) + ', ' + ago;
    }

    @AuraEnabled(cacheable=true)
    public static View getView() {
        Date today = Date.today();
        View view = new View();
        List<ApplicationForm> forms = [SELECT Application_Ref__c, CompletionDate, AccountId FROM ApplicationForm
            WHERE Stage = 'Approved' AND AccountId != null AND CompletionDate != null WITH USER_MODE ORDER BY CompletionDate ASC, CreatedDate ASC];
        // One row per customer: the earliest approval, which is when the wait began.
        Map<Id, ApplicationForm> firstForm = new Map<Id, ApplicationForm>();
        for (ApplicationForm f : forms) {
            if (!firstForm.containsKey(f.AccountId)) {
                firstForm.put(f.AccountId, f);
            }
        }
        if (firstForm.isEmpty()) {
            return view;
        }
        Set<Id> ids = firstForm.keySet();
        Set<Id> investing = new Set<Id>();
        for (FinancialAccountParty p : [SELECT AccountId FROM FinancialAccountParty WHERE AccountId IN :ids AND Role = 'Owner'
                AND FinancialAccount.Type = :INVESTMENT_TYPE AND FinancialAccount.Status != 'Closed' WITH USER_MODE]) {
            investing.add(p.AccountId);
        }
        Map<Id, String> caseByAccount = new Map<Id, String>();
        for (Case c : [SELECT CaseNumber, AccountId FROM Case WHERE AccountId IN :ids AND IsClosed = false
                AND (NOT Subject LIKE :REQUEST_SUBJECT) WITH USER_MODE ORDER BY CreatedDate ASC]) {
            if (!caseByAccount.containsKey(c.AccountId)) {
                caseByAccount.put(c.AccountId, c.CaseNumber);
            }
        }
        Map<Id, Account> accounts = new Map<Id, Account>([SELECT Name, Last_Activity_At__c, Last_Activity_Channel__c FROM Account WHERE Id IN :ids WITH USER_MODE]);
        for (ApplicationForm f : forms) {
            Id a = f.AccountId;
            if (firstForm.get(a).Id != f.Id || investing.contains(a) || !accounts.containsKey(a)) {
                continue;
            }
            Row r = new Row();
            r.accountId = a;
            r.name = accounts.get(a).Name;
            r.reference = f.Application_Ref__c;
            r.approvedOn = f.CompletionDate;
            r.daysSince = Math.max(0, f.CompletionDate.daysBetween(today));
            r.lastActivity = activityText(accounts.get(a).Last_Activity_At__c, accounts.get(a).Last_Activity_Channel__c, today);
            if (caseByAccount.containsKey(a)) {
                r.hasIssue = true;
                r.caseNumber = caseByAccount.get(a);
                view.withIssue++;
            }
            view.rows.add(r);
        }
        view.ready = view.rows.size();
        view.longestWait = view.rows.isEmpty() ? 0 : view.rows[0].daysSince;
        return view;
    }
}

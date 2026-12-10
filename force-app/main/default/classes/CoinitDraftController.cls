/** Saves and resumes a half-finished application for a signed-in customer. User mode: object and field permissions apply. */
public with sharing class CoinitDraftController {
    private static final Integer KEEP_DAYS = 30;
    private static final Set<String> ACCOUNTS = new Set<String>{ 'Everyday', 'Savings' };

    public class Draft {
        @AuraEnabled public String firstName;
        @AuraEnabled public String lastName;
        @AuraEnabled public String email;
        @AuraEnabled public String accountType;
        @AuraEnabled public Integer step;
        @AuraEnabled public String payload;
        @AuraEnabled public Datetime savedAt;
    }

    private static Boolean signedIn() {
        return UserInfo.getUserType() != 'Guest';
    }

    private static Application_Draft__c openDraft() {
        List<Application_Draft__c> found = [
            SELECT Id, First_Name__c, Last_Name__c, Email__c, Account_Type__c, Current_Step__c, Payload__c, Saved_At__c
            FROM Application_Draft__c
            WHERE OwnerId = :UserInfo.getUserId() AND Status__c = 'Draft' AND Expires_On__c >= :Date.today()
            WITH USER_MODE
            ORDER BY Saved_At__c DESC NULLS LAST
            LIMIT 1
        ];
        return found.isEmpty() ? null : found[0];
    }

    /** The customer's open draft, or null. Guests never have one. */
    @AuraEnabled
    public static Draft getDraft() {
        if (!signedIn()) {
            return null;
        }
        Application_Draft__c row = openDraft();
        if (row == null) {
            return null;
        }
        Draft d = new Draft();
        d.firstName = row.First_Name__c;
        d.lastName = row.Last_Name__c;
        d.email = row.Email__c;
        d.accountType = row.Account_Type__c;
        d.step = row.Current_Step__c == null ? 1 : Integer.valueOf(row.Current_Step__c);
        d.payload = row.Payload__c;
        d.savedAt = row.Saved_At__c;
        return d;
    }

    /** Creates or updates the single open draft. payload is the later-step answers as JSON text. */
    @AuraEnabled
    public static void saveDraft(String firstName, String lastName, String email, String accountType, Integer step, String payload) {
        if (!signedIn()) {
            throw fail('Please sign in to save your application.');
        }
        if (String.isNotBlank(accountType) && !ACCOUNTS.contains(accountType)) {
            throw fail('Choose Everyday or Savings.');
        }
        if (payload != null && payload.length() > 30000) {
            throw fail('This application is too large to save.');
        }
        if (String.isNotBlank(payload)) {
            try {
                JSON.deserializeUntyped(payload);
            } catch (Exception e) {
                throw fail('We could not save your answers.');
            }
        }
        Application_Draft__c row = openDraft();
        if (row == null) {
            row = new Application_Draft__c(Status__c = 'Draft');
        }
        row.First_Name__c = firstName?.trim().left(40);
        row.Last_Name__c = lastName?.trim().left(80);
        row.Email__c = String.isBlank(email) ? null : email.trim();
        row.Account_Type__c = String.isBlank(accountType) ? null : accountType;
        row.Current_Step__c = step == null ? 1 : Math.max(1, Math.min(step, 99));
        row.Payload__c = payload;
        row.Saved_At__c = System.now();
        row.Expires_On__c = Date.today().addDays(KEEP_DAYS);
        try {
            upsert as user row;
        } catch (DmlException e) {
            throw fail('We could not save your application. Please try again.');
        }
    }

    /** Call after a successful submit so the draft does not come back. */
    @AuraEnabled
    public static void completeDraft() {
        closeDraft('Submitted');
    }

    /** The customer chooses to start again. */
    @AuraEnabled
    public static void discardDraft() {
        closeDraft('Discarded');
    }

    private static void closeDraft(String status) {
        if (!signedIn()) {
            return;
        }
        Application_Draft__c row = openDraft();
        if (row != null) {
            row.Status__c = status;
            update as user row;
        }
    }

    private static AuraHandledException fail(String message) {
        AuraHandledException e = new AuraHandledException(message);
        e.setMessage(message);
        return e;
    }
}

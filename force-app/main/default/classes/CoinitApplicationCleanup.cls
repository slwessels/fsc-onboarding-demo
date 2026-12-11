/**
 * Deletes unfinished applications not saved for 30 days, and the files on them. Submitted applications and
 * other Leads (the waiting list) are left alone. Scheduled daily by scripts/7-schedule-cleanup.apex.
 */
public without sharing class CoinitApplicationCleanup implements Database.Batchable<SObject>, Schedulable {
    private static final Integer KEEP_DAYS = 30;

    public void execute(SchedulableContext context) {
        Database.executeBatch(new CoinitApplicationCleanup());
    }

    public Database.QueryLocator start(Database.BatchableContext context) {
        Datetime cutOff = System.now().addDays(-KEEP_DAYS);
        return Database.getQueryLocator(
            [SELECT Id FROM Lead WHERE Application_Status__c = 'In progress' AND Application_Saved_At__c < :cutOff AND IsConverted = false],
            AccessLevel.SYSTEM_MODE
        );
    }

    public void execute(Database.BatchableContext context, List<Lead> expired) {
        Set<Id> documents = new Set<Id>();
        for (ContentDocumentLink link : [SELECT ContentDocumentId FROM ContentDocumentLink WHERE LinkedEntityId IN :new Map<Id, Lead>(expired).keySet() WITH SYSTEM_MODE]) {
            documents.add(link.ContentDocumentId);
        }
        Database.delete(new List<Id>(documents), AccessLevel.SYSTEM_MODE);
        delete as system expired;
    }

    public void finish(Database.BatchableContext context) {
    }
}

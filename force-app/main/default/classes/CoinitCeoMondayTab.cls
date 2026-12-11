/** Finds the CEO Monday dashboard so the back-office tab can open it. Reads only the dashboard's id, as the signed-in user. */
public with sharing class CoinitCeoMondayTab {
    public static final String DASHBOARD = 'CoinIT_CEO_Monday';

    @AuraEnabled(cacheable=true)
    public static Id dashboardId() {
        List<Dashboard> found = [SELECT Id FROM Dashboard WHERE DeveloperName = :DASHBOARD WITH USER_MODE LIMIT 1];
        return found.isEmpty() ? null : found[0].Id;
    }
}

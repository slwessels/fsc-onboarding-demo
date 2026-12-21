/**
 * Made-up weekly cost-to-income ratio for the "Customer 360 (synthetic)" dashboard. Illustrative only: the real figure
 * needs the finance data that phase one connects. No random numbers, so every run gives the same figures.
 * Run it with scripts/14-seed-customer-360.apex; remove it with scripts/15-remove-customer-360.apex.
 * It deletes and rebuilds ONLY Weekly_KPI__c rows whose KPI is KPI_NAME, so the CEO Monday rows are never touched.
 * Note: scripts/9 and 10 (CEO Monday seed) delete every Weekly_KPI__c row, so run this again after them.
 */
public without sharing class CoinitCustomer360Seed {
    public static final String KPI_NAME = 'Cost-to-income % (illustrative)';
    // Twelve weeks, oldest first, plus the week before the first (index 0) for the change arrow. Gently falling.
    @TestVisible
    private static final List<Decimal> VALUES = new List<Decimal>{
        58.6, 58.4, 58.1, 57.6, 57.9, 57.2, 56.8, 56.5, 56.9, 56.1, 55.7, 55.4, 55.0 };

    /** Rebuilds the illustrative rows and returns how many were made. */
    public static Integer run() {
        clear();
        Date today = Date.today();
        Integer weeks = VALUES.size() - 1;
        List<Weekly_KPI__c> rows = new List<Weekly_KPI__c>();
        for (Integer i = 1; i <= weeks; i++) {
            rows.add(new Weekly_KPI__c(KPI__c = KPI_NAME, Week_Start__c = today.addDays(-7 * (weeks - (i - 1))),
                Value__c = VALUES[i], Previous_Value__c = VALUES[i - 1],
                Lower_Is_Better__c = true, Is_Strip__c = false, Is_Latest__c = i == weeks));
        }
        insert rows;
        return rows.size();
    }

    /** Deletes only the illustrative cost-to-income rows and returns how many went. */
    public static Integer clear() {
        List<Weekly_KPI__c> old = [SELECT Id FROM Weekly_KPI__c WHERE KPI__c = :KPI_NAME];
        delete old;
        return old.size();
    }
}

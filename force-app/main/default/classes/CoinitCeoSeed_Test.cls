@IsTest
private class CoinitCeoSeed_Test {
    private static Decimal avgDays(Integer fromWeek, Integer toWeekExclusive) {
        Date today = Date.today();
        Date a = today.addDays(-7 * (CoinitCeoSeed.WEEKS - fromWeek));
        Date b = today.addDays(-7 * (CoinitCeoSeed.WEEKS - toWeekExclusive));
        AggregateResult r = [SELECT AVG(Days_To_Decision__c) d FROM Lead WHERE Is_Seed__c = true AND Application_Status__c = 'Approved' AND Started_On__c >= :a AND Started_On__c < :b];
        return (Decimal) r.get('d');
    }

    private static Decimal shareWithin3(Integer fromWeek, Integer toWeekExclusive) {
        Date today = Date.today();
        Date a = today.addDays(-7 * (CoinitCeoSeed.WEEKS - fromWeek));
        Date b = today.addDays(-7 * (CoinitCeoSeed.WEEKS - toWeekExclusive));
        Integer all = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Application_Status__c = 'Approved' AND Started_On__c >= :a AND Started_On__c < :b];
        Integer fast = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Application_Status__c = 'Approved' AND Days_To_Decision__c <= 3 AND Started_On__c >= :a AND Started_On__c < :b];
        return Decimal.valueOf(fast) / all;
    }

    private static Decimal costPerApproved(String channel) {
        AggregateResult spend = [SELECT SUM(Spend_ZAR__c) s FROM Campaign_Result__c WHERE Channel__c = :channel];
        Integer approved = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Application_Status__c = 'Approved' AND Source_Channel__c = :channel];
        Assert.isTrue(approved > 0, 'no approved seed leads for ' + channel);
        return ((Decimal) spend.get('s')) / approved;
    }

    @IsTest
    static void seedBuildsRowsWithinLimits() {
        CoinitCeoSeed.Summary s = CoinitCeoSeed.run();
        Assert.isTrue(s.leads >= 150 && s.leads <= 300, 'seed size ' + s.leads);
        Assert.areEqual(s.leads, [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Email LIKE 'zzseed.%']);
        Assert.areEqual(s.forms, [SELECT COUNT() FROM ApplicationForm WHERE Lead.Is_Seed__c = true]);
        Assert.areEqual(CoinitCeoSeed.WEEKS * 6, [SELECT COUNT() FROM Campaign_Result__c]);
        Assert.areEqual(6, [SELECT COUNT() FROM Seed_Customer_Base__c]);
        Assert.areEqual(0, [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Source_Channel__c = null]);
        // No ID numbers on seed rows, so none can be a real one.
        Assert.areEqual(0, [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND ID_Number__c != null]);
    }

    @IsTest
    static void investmentReadyIsAboutFourteenPercent() {
        CoinitCeoSeed.run();
        AggregateResult r = [SELECT SUM(Customers__c) c, SUM(Investment_Customers__c) i FROM Seed_Customer_Base__c];
        Decimal customers = (Decimal) r.get('c');
        Decimal holders = (Decimal) r.get('i');
        Assert.areEqual(100000, customers);
        Assert.areEqual(14000, holders);
        Decimal pct = holders * 100 / customers;
        Assert.isTrue(pct >= 13.5 && pct <= 14.5, 'investment-ready ' + pct);
    }

    @IsTest
    static void daysToApprovalAreAboutSevenAndAHalfAndFall() {
        CoinitCeoSeed.run();
        Decimal overall = (Decimal) [SELECT AVG(Days_To_Decision__c) d FROM Lead WHERE Is_Seed__c = true AND Application_Status__c = 'Approved'][0].get('d');
        Assert.isTrue(overall >= 7 && overall <= 8, 'average days ' + overall);
        Assert.isTrue(avgDays(7, 10) < avgDays(0, 3), 'later weeks should be faster: ' + avgDays(0, 3) + ' then ' + avgDays(7, 10));
        Assert.isTrue(shareWithin3(7, 10) > shareWithin3(0, 3), 'small rise in the share finished within 3 days');
        Assert.isTrue(shareWithin3(7, 10) < 0.5, 'the rise stays small');
        // No decision is dated in the future.
        Assert.areEqual(0, [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Decision_Date__c > :Date.today()]);
        // Some approvals land in the last 7 days, so the "this week" number is not zero.
        Date recent = Date.today().addDays(-7);
        Assert.isTrue([SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Application_Status__c = 'Approved' AND Decision_Date__c >= :recent] > 0);
    }

    @IsTest
    static void costPerApprovedIsLowerOnAppAndAgentNetworkThanInfluencer() {
        CoinitCeoSeed.run();
        Decimal influencer = costPerApproved('Influencer');
        Assert.isTrue(costPerApproved('App') < influencer, 'App vs Influencer');
        Assert.isTrue(costPerApproved('Agent network') < influencer, 'Agent network vs Influencer');
    }

    @IsTest
    static void growthIsModest() {
        CoinitCeoSeed.run();
        Date today = Date.today();
        Integer first = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Started_On__c < :today.addDays(-63)];
        Integer last = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Started_On__c >= :today.addDays(-7)];
        Assert.isTrue(last > first && last < first * 2, 'first week ' + first + ', last week ' + last);
    }

    @IsTest
    static void consentShareOfApprovedAndLatestConsentAreSet() {
        CoinitCeoSeed.run();
        Integer approved = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Application_Status__c = 'Approved'];
        Integer consented = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Application_Status__c = 'Approved' AND WhatsApp_Consent__c = true];
        Decimal share = Decimal.valueOf(consented) / approved;
        Assert.isTrue(share >= 0.60 && share <= 0.75, 'consent share ' + share);
        Assert.areEqual(0, [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND WhatsApp_Consent__c = true AND WhatsApp_Consent_At__c = null]);
        Assert.isNotNull([SELECT MAX(WhatsApp_Consent_At__c) m FROM Lead WHERE Is_Seed__c = true][0].get('m'));
    }

    @IsTest
    static void runningAgainReplacesOnlySeedRows() {
        Lead real = new Lead(LastName = 'Real Test', Company = 'Real Test', Email = 'real.test@example.com', Application_Status__c = 'Submitted');
        // A non-seed Lead that even has the seed email prefix must survive, and so must a seed-flagged Lead with another email.
        Lead lookalike = new Lead(LastName = 'Lookalike', Company = 'Lookalike', Email = 'zzseed.manual@example.com', Application_Status__c = 'In progress');
        Lead flagged = new Lead(LastName = 'Flagged', Company = 'Flagged', Email = 'other.flagged@example.com', Is_Seed__c = true, Application_Status__c = 'In progress');
        insert new List<Lead>{ real, lookalike, flagged };
        CoinitCeoSeed.Summary first = CoinitCeoSeed.run();
        Set<Id> firstIds = new Map<Id, Lead>([SELECT Id FROM Lead WHERE Is_Seed__c = true AND Email LIKE 'zzseed.0%']).keySet();
        CoinitCeoSeed.Summary second = CoinitCeoSeed.run();
        Assert.areEqual(first.leads, second.leads);
        // Rebuilt: the earlier seed rows are gone and replaced, never duplicated.
        Assert.areEqual(first.leads, [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Email LIKE 'zzseed.%']);
        Assert.areEqual(0, [SELECT COUNT() FROM Lead WHERE Id IN :firstIds]);
        Assert.areEqual(second.forms, [SELECT COUNT() FROM ApplicationForm WHERE Lead.Is_Seed__c = true]);
        Assert.areEqual(CoinitCeoSeed.WEEKS * 6, [SELECT COUNT() FROM Campaign_Result__c]);
        Assert.areEqual(6, [SELECT COUNT() FROM Seed_Customer_Base__c]);
        // Non-seed Leads were never touched.
        Assert.areEqual(1, [SELECT COUNT() FROM Lead WHERE Id = :real.Id]);
        Assert.areEqual(1, [SELECT COUNT() FROM Lead WHERE Id = :lookalike.Id]);
        Assert.areEqual(1, [SELECT COUNT() FROM Lead WHERE Id = :flagged.Id]);
    }

    @IsTest
    static void seedLeadsAreNotRemovedByTheThirtyDayCleanup() {
        CoinitCeoSeed.run();
        Integer before = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true];
        Test.startTest();
        Database.executeBatch(new CoinitApplicationCleanup());
        Test.stopTest();
        Assert.areEqual(before, [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true]);
    }
}

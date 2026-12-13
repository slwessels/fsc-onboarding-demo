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
        Assert.isTrue(s.leads >= 250 && s.leads <= 320, 'seed size ' + s.leads);
        Assert.areEqual(s.leads, [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Email LIKE 'zzseed.%']);
        Assert.areEqual(s.forms, [SELECT COUNT() FROM ApplicationForm WHERE Lead.Is_Seed__c = true]);
        Assert.areEqual(12, CoinitCeoSeed.WEEKS);
        Assert.areEqual(CoinitCeoSeed.WEEKS * 6, [SELECT COUNT() FROM Campaign_Result__c]);
        Assert.areEqual(0, [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Application_Ref__c = null]);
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
        Assert.isTrue(avgDays(9, 12) < avgDays(0, 3), 'later weeks should be faster: ' + avgDays(0, 3) + ' then ' + avgDays(9, 12));
        Assert.isTrue(shareWithin3(9, 12) > shareWithin3(0, 3), 'small rise in the share finished within 3 days');
        Assert.isTrue(shareWithin3(9, 12) < 0.5, 'the rise stays small');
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
        Integer first = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Started_On__c >= :today.addDays(-7 * CoinitCeoSeed.WEEKS) AND Started_On__c < :today.addDays(-7 * (CoinitCeoSeed.WEEKS - 1))];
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

    @IsTest
    static void twelveWeeksOfLeadsEveryWeekHasApprovals() {
        CoinitCeoSeed.run();
        Date today = Date.today();
        for (Integer w = 0; w < CoinitCeoSeed.WEEKS; w++) {
            Date a = today.addDays(-7 * (CoinitCeoSeed.WEEKS - w));
            Date b = a.addDays(7);
            Assert.isTrue([SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Started_On__c >= :a AND Started_On__c < :b] >= 15, 'week ' + w + ' too small');
            Assert.isTrue([SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Application_Status__c = 'Approved' AND Started_On__c >= :a AND Started_On__c < :b] >= 5, 'week ' + w + ' has few approvals');
        }
        Assert.areEqual(CoinitCeoSeed.WEEKS, [SELECT COUNT() FROM Weekly_KPI__c WHERE KPI__c = 'New accounts approved']);
    }

    @IsTest
    static void appIsTheStarAndInfluencerTheWeakChannel() {
        CoinitCeoSeed.run();
        Map<String, Decimal> rate = new Map<String, Decimal>();
        for (String ch : new List<String>{ 'Email', 'SMS', 'App', 'Web', 'Influencer', 'Agent network' }) {
            Decimal all = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Source_Channel__c = :ch];
            Decimal ok = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Source_Channel__c = :ch AND Application_Status__c = 'Approved'];
            Assert.isTrue(all >= 10, ch + ' has too few leads');
            rate.put(ch, ok / all);
        }
        for (String ch : rate.keySet()) {
            if (ch != 'App') { Assert.isTrue(rate.get('App') > rate.get(ch), 'App should lead ' + ch); }
            if (ch != 'Influencer') { Assert.isTrue(rate.get('Influencer') < rate.get(ch), 'Influencer should trail ' + ch); }
        }
        AggregateResult cr = [SELECT SUM(Spend_ZAR__c) s, SUM(Approved__c) a FROM Campaign_Result__c WHERE Channel__c = 'App'];
        Assert.isTrue((Decimal) cr.get('a') > 0);
        Date firstWeek = Date.today().addDays(-7 * CoinitCeoSeed.WEEKS);
        // The earlier week of leads only feeds the first week's decisions; campaign rows cover the twelve weeks.
        Integer fromLeads = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Source_Channel__c = 'App' AND Application_Status__c = 'Approved' AND Started_On__c >= :firstWeek];
        Assert.areEqual(fromLeads, ((Decimal) cr.get('a')).intValue(), 'campaign approvals match the leads');
    }

    @IsTest
    static void oneBadWeekHasIdMismatchReferralsAndSlowApprovals() {
        CoinitCeoSeed.run();
        Date today = Date.today();
        Date a = today.addDays(-7 * (CoinitCeoSeed.WEEKS - CoinitCeoSeed.BAD_WEEK));
        Date b = a.addDays(7);
        Integer badIdMismatch = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Referral_Reason__c = 'ID mismatch' AND Started_On__c >= :a AND Started_On__c < :b];
        Integer otherIdMismatch = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Referral_Reason__c = 'ID mismatch' AND Started_On__c >= :a.addDays(-7) AND Started_On__c < :a];
        Assert.isTrue(badIdMismatch >= otherIdMismatch + 5, 'bad week ' + badIdMismatch + ' vs before ' + otherIdMismatch);
        Assert.isTrue(avgDays(CoinitCeoSeed.BAD_WEEK, CoinitCeoSeed.BAD_WEEK + 1) > avgDays(CoinitCeoSeed.BAD_WEEK - 1, CoinitCeoSeed.BAD_WEEK) + 2);
    }

    @IsTest
    static void everyReportHasRowsToShow() {
        CoinitCeoSeed.run();
        Date d7 = Date.today().addDays(-7);
        Date d3 = Date.today().addDays(-3);
        Date d28 = Date.today().addDays(-28);
        Assert.isTrue([SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Application_Status__c = 'Approved' AND Decision_Date__c >= :d7] >= 8, 'last 7 days');
        Assert.isTrue([SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Application_Status__c IN ('In progress', 'Submitted', 'Under review') AND Started_On__c < :d3 AND Started_On__c >= :d28] >= 10, 'open over 3 days');
        Assert.isTrue([SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Application_Status__c = 'Declined'] > 0);
        Assert.isTrue([SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Application_Status__c = 'Under review' AND Referral_Reason__c = null] == 0, 'every referral has a reason');
        for (String reason : new List<String>{ 'ID mismatch', 'Address mismatch', 'Duplicate email' }) {
            Assert.isTrue([SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Referral_Reason__c = :reason] > 0, reason);
        }
        Assert.isTrue([SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Device_Type__c = 'Mobile'] > 0);
        Assert.isTrue([SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Device_Type__c = 'Desktop'] > 0);
        // Funnel stage: all five stages occur.
        Set<String> stages = new Set<String>();
        for (Lead l : [SELECT Funnel_Stage__c FROM Lead WHERE Is_Seed__c = true]) { stages.add(l.Funnel_Stage__c); }
        Assert.areEqual(5, stages.size(), String.valueOf(stages));
        // Weekly KPI: five strip numbers marked latest, each with a previous value, plus p90.
        Assert.areEqual(5, [SELECT COUNT() FROM Weekly_KPI__c WHERE Is_Latest__c = true AND Is_Strip__c = true AND Previous_Value__c != null]);
        Assert.isTrue([SELECT COUNT() FROM Weekly_KPI__c WHERE KPI__c = 'P90 days to approve'] == CoinitCeoSeed.WEEKS);
        for (Weekly_KPI__c k : [SELECT Strip_Label__c FROM Weekly_KPI__c WHERE Is_Latest__c = true AND Is_Strip__c = true]) {
            Assert.isTrue(k.Strip_Label__c.contains('vs last week'), k.Strip_Label__c);
        }
        // Change against last week: signed percent, matches the two values.
        for (Weekly_KPI__c k : [SELECT Value__c, Previous_Value__c, Change_Pct__c FROM Weekly_KPI__c WHERE Is_Latest__c = true AND Is_Strip__c = true]) {
            Decimal expected = k.Previous_Value__c == 0 ? 0 : ((k.Value__c - k.Previous_Value__c) / k.Previous_Value__c * 100).setScale(0, RoundingMode.HALF_UP);
            Assert.isTrue(Math.abs(k.Change_Pct__c - expected) <= 1, 'change ' + k.Change_Pct__c + ' vs ' + expected);
        }
        // Risk gauges: every row is 0 or a full 100 percent, so the average is a real percentage from 0 to 100.
        // The gauge reports leave out In progress rows, so the test does the same.
        for (AggregateResult r : [SELECT AVG(Manual_Review__c) m, AVG(KYC_Pass__c) k FROM Lead WHERE Is_Seed__c = true AND Application_Status__c != 'In progress']) {
            Decimal m = (Decimal) r.get('m'), k = (Decimal) r.get('k');
            Assert.isTrue(m >= 0 && m <= 100, 'manual review average ' + m);
            Assert.isTrue(k >= 0 && k <= 100, 'kyc pass average ' + k);
        }
        // Customer base: activation and early balance.
        for (Seed_Customer_Base__c c : [SELECT Activated_First_Month__c, Avg_Early_Balance_ZAR__c, Customers__c FROM Seed_Customer_Base__c]) {
            Assert.isTrue(c.Activated_First_Month__c > 0 && c.Activated_First_Month__c < c.Customers__c && c.Avg_Early_Balance_ZAR__c > 0);
        }
    }

    @IsTest
    static void realApplicationsStayNextToSeedRowsAndRemoveDeletesOnlySeed() {
        Lead real = new Lead(LastName = 'Real Test', Company = 'Real Test', Email = 'zzdemo.real@example.com', Application_Status__c = 'In progress',
            Application_Step__c = 2, Started_On__c = Date.today().addDays(-5), Source_Channel__c = 'Web');
        insert real;
        CoinitCeoSeed.run();
        Assert.areEqual(1, [SELECT COUNT() FROM Lead WHERE Id = :real.Id]);
        CoinitCeoSeed.Summary removed = CoinitCeoSeed.removeAll();
        Assert.isTrue(removed.leads > 0);
        Assert.areEqual(0, [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Email LIKE 'zzseed.%']);
        Assert.areEqual(0, [SELECT COUNT() FROM Campaign_Result__c]);
        Assert.areEqual(0, [SELECT COUNT() FROM Weekly_KPI__c]);
        Assert.areEqual(0, [SELECT COUNT() FROM Seed_Customer_Base__c]);
        Assert.areEqual(1, [SELECT COUNT() FROM Lead WHERE Id = :real.Id]);
        // Rebuild after removal works, and the Lead formula for a real open application is set.
        CoinitCeoSeed.run();
        Lead again = [SELECT Days_Open__c, Funnel_Stage__c FROM Lead WHERE Id = :real.Id];
        Assert.areEqual(5, again.Days_Open__c);
        Assert.areEqual('1 Started', again.Funnel_Stage__c);
    }

    @IsTest
    static void riskGaugesLookHealthyAndWeekNineIsTheDip() {
        CoinitCeoSeed.run();
        AggregateResult r = [SELECT AVG(Manual_Review__c) m, AVG(KYC_Pass__c) k FROM Lead WHERE Is_Seed__c = true AND Application_Status__c != 'In progress'];
        Decimal m = (Decimal) r.get('m'), k = (Decimal) r.get('k');
        Assert.isTrue(k >= 93 && k <= 96, 'KYC pass rate ' + k);
        Assert.isTrue(m >= 8 && m <= 12, 'manual review share ' + m);
        // Week 9 (BAD_WEEK 8) has more ID mismatch referrals than any other week and the fewest approvals.
        Map<Integer, Integer> idByWeek = new Map<Integer, Integer>();
        Map<Integer, Integer> approvedByWeek = new Map<Integer, Integer>();
        Date first = Date.today().addDays(-7 * CoinitCeoSeed.WEEKS);
        for (Lead l : [SELECT Started_On__c, Referral_Reason__c, Application_Status__c FROM Lead WHERE Is_Seed__c = true AND Started_On__c >= :first]) {
            Integer w = (first.daysBetween(l.Started_On__c) - Math.mod(first.daysBetween(l.Started_On__c), 7)) / 7;
            if (l.Referral_Reason__c == 'ID mismatch') { idByWeek.put(w, (idByWeek.get(w) == null ? 0 : idByWeek.get(w)) + 1); }
            if (l.Application_Status__c == 'Approved') { approvedByWeek.put(w, (approvedByWeek.get(w) == null ? 0 : approvedByWeek.get(w)) + 1); }
        }
        for (Integer w : idByWeek.keySet()) {
            if (w != CoinitCeoSeed.BAD_WEEK) { Assert.isTrue(idByWeek.get(CoinitCeoSeed.BAD_WEEK) > idByWeek.get(w), 'ID mismatch week ' + w); }
        }
        for (Integer w : approvedByWeek.keySet()) {
            if (w != CoinitCeoSeed.BAD_WEEK) { Assert.isTrue(approvedByWeek.get(CoinitCeoSeed.BAD_WEEK) < approvedByWeek.get(w), 'approvals week ' + w); }
        }
    }

    /** The 7-day gauge, the headline Approved tile and the last weekly bar all count the same rows (decided 7 days ago to yesterday). */
    @IsTest
    static void gaugeEqualsHeadlineEqualsLastWeeklyBar() {
        CoinitCeoSeed.run();
        // Same filter as the gauge report Approved_This_Week: approved, Decision Days Ago 1 to 7.
        Integer gauge = [SELECT COUNT() FROM Lead WHERE Application_Status__c = 'Approved' AND Decision_Days_Ago__c >= 1 AND Decision_Days_Ago__c <= 7];
        Weekly_KPI__c headline = [SELECT Value__c, Week_Label__c FROM Weekly_KPI__c WHERE KPI__c = 'New accounts approved' AND Is_Latest__c = true];
        Assert.isTrue(gauge > 0, 'gauge is empty');
        Assert.areEqual(gauge, headline.Value__c.intValue(), 'gauge vs headline');
        // The last bar of "approvals by week" groups Decision Week, and its label is the headline week label.
        Integer lastBar = 0;
        Integer bars = 0;
        Set<String> labels = new Set<String>();
        for (Lead l : [SELECT Decision_Week__c FROM Lead WHERE Application_Status__c = 'Approved' AND Decision_Week__c != null AND Decision_Days_Ago__c <= 91]) {
            labels.add(l.Decision_Week__c);
            if (l.Decision_Week__c == headline.Week_Label__c) { lastBar++; }
        }
        Assert.areEqual(gauge, lastBar, 'gauge vs last weekly bar ' + headline.Week_Label__c + ' in ' + labels);
        // Other labelled bars do not reuse the label, and the labels are short.
        for (String label : labels) { Assert.isTrue(label.length() <= 3, label); }
    }

    @IsTest
    static void chartLabelFieldsAreShortAndNamed() {
        CoinitCeoSeed.run();
        Lead real = new Lead(LastName = 'Real Label', Company = 'Real Label', Email = 'zzdemo.label@example.com', Application_Status__c = 'In progress', Application_Step__c = 2, Started_On__c = Date.today().addDays(-2));
        insert real;
        Assert.areEqual('Not recorded', [SELECT Device_Label__c FROM Lead WHERE Id = :real.Id].Device_Label__c);
        Assert.areEqual('1 Start', [SELECT Funnel_Short__c FROM Lead WHERE Id = :real.Id].Funnel_Short__c);
        Set<String> consent = new Set<String>();
        Set<String> device = new Set<String>();
        for (Lead l : [SELECT Consent_Label__c, Device_Label__c FROM Lead WHERE Is_Seed__c = true]) { consent.add(l.Consent_Label__c); device.add(l.Device_Label__c); }
        Assert.areEqual(new Set<String>{ 'Consent given', 'No consent' }, consent);
        Assert.areEqual(new Set<String>{ 'Mobile', 'Desktop' }, device);
    }
}

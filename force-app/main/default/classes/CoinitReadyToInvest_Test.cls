@IsTest
private class CoinitReadyToInvest_Test {
    @IsTest
    static void showsOnlySevenReadyCustomersOldestFirst() {
        CoinitReadySeed.run();
        CoinitReadyToInvest.View v = CoinitReadyToInvest.getView();
        System.assertEquals(7, v.ready);
        System.assertEquals(7, v.rows.size());
        System.assertEquals(2, v.withIssue);
        System.assertEquals(41, v.longestWait);
        for (Integer i = 1; i < v.rows.size(); i++) {
            System.assert(v.rows[i - 1].daysSince >= v.rows[i].daysSince, 'longest wait first');
        }
        System.assertEquals(41, v.rows[0].daysSince);
        System.assert(v.rows[0].reference.startsWith('CI-'));
        Set<String> names = new Set<String>();
        for (CoinitReadyToInvest.Row r : v.rows) {
            names.add(r.name);
        }
        System.assert(!names.contains('Mpho Demo'), 'already investing must not show');
        System.assert(!names.contains('Busisiwe Demo'), 'not approved must not show');
    }

    @IsTest
    static void flagsOpenCaseButNotClosedOne() {
        CoinitReadySeed.run();
        Integer flagged = 0;
        for (CoinitReadyToInvest.Row r : CoinitReadyToInvest.getView().rows) {
            if (r.hasIssue) {
                flagged++;
                System.assert(r.caseNumber != null);
            }
            if (r.name == 'Johan Demo') {
                System.assertEquals(false, r.hasIssue, 'only a closed case');
                System.assertEquals('None held', r.lastActivity);
            }
        }
        System.assertEquals(2, flagged);
    }

    @IsTest
    static void investmentRequestCaseIsNotAnIssue() {
        CoinitReadySeed.run();
        Account a = [SELECT Id FROM Account WHERE PersonEmail = 'zzdemo.ready.07@example.com'];
        insert new Case(AccountId = a.Id, Subject = 'CoinIT demo investment request: Retirement', Status = 'New');
        System.assertEquals(2, CoinitReadyToInvest.getView().withIssue);
    }

    @IsTest
    static void lastActivityText() {
        Date today = Date.newInstance(2026, 12, 15);
        System.assertEquals('None held', CoinitReadyToInvest.activityText(null, null, today));
        System.assertEquals('App, today', CoinitReadyToInvest.activityText(DateTime.newInstance(2026, 12, 15, 8, 0, 0), 'App', today));
        System.assertEquals('Web, 1 day ago', CoinitReadyToInvest.activityText(DateTime.newInstance(2026, 12, 14, 8, 0, 0), 'Web', today));
        System.assertEquals('App, 3 days ago', CoinitReadyToInvest.activityText(DateTime.newInstance(2026, 12, 12, 8, 0, 0), 'App', today));
    }

    @IsTest
    static void emptyWhenNobodyIsReady() {
        CoinitReadyToInvest.View v = CoinitReadyToInvest.getView();
        System.assertEquals(0, v.ready);
        System.assertEquals(0, v.rows.size());
        System.assertEquals(0, v.longestWait);
    }

    @IsTest
    static void userWithoutAccessGetsNoRows() {
        List<Profile> p = [SELECT Id FROM Profile WHERE Name = 'Minimum Access - Salesforce' LIMIT 1];
        if (p.isEmpty()) {
            return;
        }
        CoinitReadySeed.run();
        User u = new User(Alias = 'zzrdy', Email = 'zzdemo.ready.user@example.com', Username = 'zzdemo.ready.user' + System.currentTimeMillis() + '@example.com',
            LastName = 'NoAccess', ProfileId = p[0].Id, TimeZoneSidKey = 'Africa/Johannesburg', LocaleSidKey = 'en_ZA',
            EmailEncodingKey = 'UTF-8', LanguageLocaleKey = 'en_US');
        insert u;
        System.runAs(u) {
            try {
                System.assertEquals(0, CoinitReadyToInvest.getView().rows.size());
            } catch (Exception e) {
                System.assert(true, 'no access is refused');
            }
        }
    }
}

@IsTest
private class CoinitTaxLookupService_Test {
    @IsTest
    static void returnsOnlyAMaskedNumber() {
        CoinitTaxLookupService.Result r = CoinitTaxLookupService.lookup('South Africa', 'thandi.demo@example.com', true);
        System.assertEquals('Found', r.status);
        System.assert(Pattern.matches('\\*{6}\\d{4}', r.maskedTaxNumber), r.maskedTaxNumber);
        System.assert(r.source.contains('simulated'));
        System.assert(r.requestJson.contains('t***@example.com'));
        System.assert(!r.requestJson.contains('thandi'));
        System.assert(r.responseJson.contains('Simulated response'));
    }

    @IsTest
    static void sameInputGivesSameDigits() {
        String a = CoinitTaxLookupService.lookup('South Africa', 'a@example.com', true).maskedTaxNumber;
        String b = CoinitTaxLookupService.lookup('South Africa', 'a@example.com', true).maskedTaxNumber;
        System.assertEquals(a, b);
    }

    @IsTest
    static void unitedStatesUsesTheIrsLabel() {
        System.assert(CoinitTaxLookupService.lookup('USA', 'a@example.com', true).source.startsWith('IRS'));
    }

    @IsTest
    static void notFoundPath() {
        CoinitTaxLookupService.Result r = CoinitTaxLookupService.lookup('South Africa', 'nomatch.test@example.com', true);
        System.assertEquals('Not found', r.status);
        System.assertEquals(null, r.maskedTaxNumber);
    }

    @IsTest
    static void needsConsentAndInputs() {
        for (List<Object> args : new List<List<Object>>{
            new List<Object>{ 'South Africa', 'a@example.com', false },
            new List<Object>{ '', 'a@example.com', true },
            new List<Object>{ 'South Africa', 'not-an-email', true } }) {
            try {
                CoinitTaxLookupService.lookup((String) args[0], (String) args[1], (Boolean) args[2]);
                System.assert(false, 'should have been refused');
            } catch (AuraHandledException e) {
                System.assertNotEquals(null, e.getMessage());
            }
        }
    }
}

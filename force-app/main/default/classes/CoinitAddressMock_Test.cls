@IsTest
private class CoinitAddressMock_Test {
    @IsTest
    static void guestGetsAMadeUpSimulatedAddress() {
        User guest = [SELECT Id FROM User WHERE UserType = 'Guest' AND Name = 'CoinIT Bank Site Guest User' WITH SYSTEM_MODE];
        List<CoinitAddressMock.Address> found = new List<CoinitAddressMock.Address>();
        System.runAs(guest) {
            for (Integer i = 0; i < 20; i++) {
                found.add(CoinitAddressMock.lookup());
            }
        }
        Set<String> provinces = new Set<String>{ 'Eastern Cape', 'Free State', 'Gauteng', 'KwaZulu-Natal', 'Limpopo', 'Mpumalanga',
            'North West', 'Northern Cape', 'Western Cape' };
        for (CoinitAddressMock.Address a : found) {
            Assert.isTrue(a.simulated, 'always labelled simulated');
            Assert.isTrue(String.isNotBlank(a.street) && String.isNotBlank(a.suburb) && String.isNotBlank(a.city));
            Assert.isTrue(provinces.contains(a.province), a.province);
            Assert.isTrue(Pattern.matches('[0-9]{4}', a.postalCode), a.postalCode);
        }
    }

    @IsTest
    static void aPdfIsReadLikeAnImage() {
        String typed = '{"street":"4 Sample Lane","suburb":"Demo Park","city":"Sampleton","postalCode":"0001"}';
        Assert.areEqual('4 Sample Lane, Demo Park, Sampleton, 0001', CoinitAddressMock.read(typed, 'statement.pdf'));
        Assert.areEqual(CoinitAddressMock.MISMATCH, CoinitAddressMock.read(typed, 'Mismatch.PDF'));
    }
}

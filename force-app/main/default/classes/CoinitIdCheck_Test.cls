@IsTest
private class CoinitIdCheck_Test {
    @IsTest
    static void readsAnIdNumber() {
        CoinitIdNumber id = CoinitIdNumber.parse('9004129999085');
        System.assert(id.valid);
        System.assertEquals(Date.newInstance(1990, 4, 12), id.birthDate);
        System.assertEquals('Male', id.gender);
        System.assertEquals('South African citizen', id.citizenship);
        System.assertEquals('*********9085', CoinitIdNumber.mask('9004129999085'));
    }

    @IsTest
    static void rejectsBadIds() {
        for (String bad : new List<String>{ null, '', '123', '9004129999086', 'abcdefghijklm', '9013329999087' }) {
            System.assert(!CoinitIdNumber.parse(bad).valid, 'should be invalid: ' + bad);
        }
    }

    @IsTest
    static void mockHomeAffairsFollowsTheDemoRules() {
        CoinitHomeAffairsMock.Record ok = CoinitHomeAffairsMock.lookup('9004129999085', 'Thandi', 'Demo');
        System.assertEquals('Found', ok.status);
        System.assertEquals('Demo', ok.lastName);
        System.assert(ok.portrait.startsWith('data:image/svg+xml;base64,'));
        System.assertEquals('Dlamini', CoinitHomeAffairsMock.lookup('9201189998086', '', '').lastName);
        System.assertEquals(true, CoinitHomeAffairsMock.lookup('7811029997080', 'P', 'V').deceased);
        System.assertEquals('Not found', CoinitHomeAffairsMock.lookup('123', 'A', 'B').status);
    }

    @IsTest
    static void documentUploadNeedsTheRightReferenceAndEmail() {
        Lead l = new Lead(FirstName = 'A', LastName = 'B', Company = 'C', Email = 'doc@example.com', Application_Ref__c = 'CI-2026-555555');
        insert l;
        // a 1x1 PNG
        String png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
        System.assert(CoinitDocumentController.upload('CI-2026-555555', 'DOC@example.com', 'ID document', 'id.png', png).contains('received'));
        System.assertEquals(1, [SELECT COUNT() FROM ContentDocumentLink WHERE LinkedEntityId = :l.Id]);
        for (List<String> bad : new List<List<String>>{
            new List<String>{ 'CI-2026-000000', 'doc@example.com', 'ID document', png },
            new List<String>{ 'CI-2026-555555', 'other@example.com', 'ID document', png },
            new List<String>{ 'CI-2026-555555', 'doc@example.com', 'Selfie', png },
            new List<String>{ 'CI-2026-555555', 'doc@example.com', 'ID document', EncodingUtil.base64Encode(Blob.valueOf('not an image')) } }) {
            try {
                CoinitDocumentController.upload(bad[0], bad[1], bad[2], 'x.png', bad[3]);
                System.assert(false, 'should be refused');
            } catch (AuraHandledException e) {
                System.assertNotEquals(null, e.getMessage());
            }
        }
    }

    @IsTest
    static void backOfficeViewComparesGivenAndOfficialDetails() {
        Lead l = new Lead(FirstName = 'Lerato', LastName = 'Mokoena', Company = 'C', Email = 'v@example.com', ID_Number__c = '9201189998086', Application_Ref__c = 'CI-2026-444444');
        insert l;
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(l.Id);
        System.assert(v.hasLead);
        System.assert(v.verdict.startsWith('Check needed'), v.verdict);
        System.assertEquals('*********8086', v.maskedId);
        Lead good = new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'C', Email = 'g@example.com', ID_Number__c = '9004129999085');
        insert good;
        System.assertEquals('Details match the Home Affairs record', CoinitIdCheckController.getView(good.Id).verdict);
    }
}

@IsTest
private class CoinitDocumentController_Test {
    // a 1x1 PNG
    private static final String PNG = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
    // a few bytes that start with %PDF-1.4, and a text file
    private static final String PDF = EncodingUtil.base64Encode(Blob.valueOf('%PDF-1.4 made-up demo file'));
    private static final String TXT = EncodingUtil.base64Encode(Blob.valueOf('just some text, not a document'));
    private static final String TYPED = '{"street":"4 Sample Lane","suburb":"Demo Park","city":"Sampleton","postalCode":"0001"}';

    private static User guest() {
        return [SELECT Id FROM User WHERE UserType = 'Guest' AND Name = 'CoinIT Bank Site Guest User'];
    }

    // Call inside System.runAs(guest()).
    private static CoinitApplicationController.Started start() {
        return CoinitApplicationController.start('Thandi', 'Demo', 'doc@example.com', '0825550101', '9004129999085', 'Everyday', false, false, null, null);
    }

    private static void uploadId(CoinitApplicationController.Started a) {
        CoinitDocumentController.upload(a.reference, a.resumeCode, 'ID document', 'id.png', PNG, null, null, null);
    }

    private static CoinitDocumentController.Received uploadProof(CoinitApplicationController.Started a, String fileName, Date dated, String addressJson) {
        return CoinitDocumentController.upload(a.reference, a.resumeCode, 'Proof of address', fileName, PNG, 'Bill', dated, addressJson);
    }

    private static Lead lead(String reference) {
        return [
            SELECT Id, Proof_Type__c, Proof_Date__c, Proof_Address_Read__c, Document_Uploads__c
            FROM Lead WHERE Application_Ref__c = :reference WITH SYSTEM_MODE
        ];
    }

    private static List<Attachment> filesOn(String reference) {
        return [SELECT Id, Description, ContentType FROM Attachment WHERE ParentId = :lead(reference).Id WITH SYSTEM_MODE ORDER BY Description];
    }

    private static void refused(String reference, String code, String docType, String base64, String proofType, Date dated) {
        try {
            CoinitDocumentController.upload(reference, code, docType, 'x.png', base64, proofType, dated, null);
            Assert.fail('should be refused');
        } catch (AuraHandledException e) {
            Assert.isNotNull(e.getMessage());
        }
    }

    @IsTest
    static void aGuestCanUploadToTheirOwnApplication() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
            Assert.isFalse(CoinitDocumentController.status(a.reference, a.resumeCode).hasId);
            uploadId(a);
            CoinitDocumentController.Status saved = CoinitDocumentController.status(a.reference, a.resumeCode);
            Assert.isTrue(saved.hasId);
            Assert.isFalse(saved.hasAddress);
        }
        List<Attachment> files = filesOn(a.reference);
        Assert.areEqual(1, files.size());
        Assert.areEqual('ID document', files[0].Description);
        // The back office still finds the ID photo.
        CoinitIdCheckController.View view = CoinitIdCheckController.getView(lead(a.reference).Id);
        Assert.areEqual('/servlet/servlet.FileDownload?file=' + files[0].Id, view.photoUrl);
    }

    @IsTest
    static void acceptsAPhotoAtTheSizeLimit() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
            // A PNG header, padded to the largest size we accept.
            CoinitDocumentController.upload(a.reference, a.resumeCode, 'ID document', 'big.png', 'iVBORw0K' + 'A'.repeat(1999992), null, null, null);
        }
        Assert.areEqual(1, filesOn(a.reference).size());
    }

    @IsTest
    static void aReTakeReplacesTheEarlierFileOfThatTypeOnly() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
            uploadId(a);
            uploadProof(a, 'bill.png', CoinitDocumentController.today(), TYPED);
        }
        Set<Id> first = new Map<Id, Attachment>(filesOn(a.reference)).keySet().clone();
        System.runAs(guest()) {
            uploadId(a);
        }
        List<Attachment> files = filesOn(a.reference);
        Assert.areEqual(2, files.size());
        Assert.isFalse(first.contains(files[0].Id), 'the ID photo is new');
        Assert.isTrue(first.contains(files[1].Id), 'the proof of address is untouched');
    }

    @IsTest
    static void proofOfAddressIsReadBySimulation() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
            Assert.areEqual('4 Sample Lane, Demo Park, Sampleton, 0001', uploadProof(a, 'bill.png', CoinitDocumentController.today().addMonths(-3), TYPED).readAddress);
        }
        Lead saved = lead(a.reference);
        Assert.areEqual('Bill', saved.Proof_Type__c);
        Assert.areEqual(CoinitDocumentController.today().addMonths(-3), saved.Proof_Date__c);
        Assert.areEqual('4 Sample Lane, Demo Park, Sampleton, 0001', saved.Proof_Address_Read__c);
        System.runAs(guest()) {
            Assert.areEqual(CoinitAddressMock.MISMATCH, uploadProof(a, 'my-MisMatch.jpg', CoinitDocumentController.today(), TYPED).readAddress);
            Assert.isNull(uploadProof(a, 'bill.png', CoinitDocumentController.today(), null).readAddress);
            Assert.isNull(uploadProof(a, 'bill.png', CoinitDocumentController.today(), 'not json').readAddress);
            CoinitDocumentController.Status status = CoinitDocumentController.status(a.reference, a.resumeCode);
            Assert.isTrue(status.hasAddress);
            Assert.isFalse(status.hasId);
            Assert.isNull(status.readAddress);
            Assert.areEqual('Bill', status.proofType);
            Assert.areEqual(CoinitDocumentController.today(), status.proofDate);
        }
        Assert.areEqual(1, filesOn(a.reference).size());
    }

    @IsTest
    static void theBackOfficeStillShowsAnIdSavedAsAFile() {
        Lead l = new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'C', ID_Number__c = '9004129999085');
        insert as system l;
        ContentVersion older = new ContentVersion(Title = 'Older ID', PathOnClient = 'id.png', VersionData = EncodingUtil.base64Decode(PNG),
            Description = 'ID document', FirstPublishLocationId = l.Id);
        insert older;
        Assert.areEqual('/sfc/servlet.shepherd/version/download/' + older.Id, CoinitIdCheckController.getView(l.Id).photoUrl);
    }

    @IsTest
    static void refusesWrongCodeTypeContentSizeAndDate() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
            String text = EncodingUtil.base64Encode(Blob.valueOf('not an image'));
            refused('CI-2026-000000', a.resumeCode, 'ID document', PNG, null, null);
            refused(a.reference, 'f'.repeat(64), 'ID document', PNG, null, null);
            refused(a.reference, a.resumeCode.toUpperCase(), 'ID document', PNG, null, null);
            refused(a.reference, null, 'ID document', PNG, null, null);
            refused(a.reference, a.resumeCode, 'Selfie', PNG, null, null);
            refused(a.reference, a.resumeCode, 'ID document', null, null, null);
            refused(a.reference, a.resumeCode, 'ID document', text, null, null);
            refused(a.reference, a.resumeCode, 'ID document', '!!!', null, null);
            refused(a.reference, a.resumeCode, 'ID document', PNG + 'A'.repeat(3000000), null, null);
            refused(a.reference, a.resumeCode, 'Proof of address', PNG, 'Selfie', CoinitDocumentController.today());
            refused(a.reference, a.resumeCode, 'Proof of address', PNG, 'Lease', null);
            refused(a.reference, a.resumeCode, 'Proof of address', PNG, 'Bank statement', CoinitDocumentController.today().addDays(1));
            refused(a.reference, a.resumeCode, 'Proof of address', PNG, 'Bill', CoinitDocumentController.today().addMonths(-3).addDays(-1));
            try {
                CoinitDocumentController.status(a.reference, 'f'.repeat(64));
                Assert.fail('should be refused');
            } catch (AuraHandledException e) {
                Assert.isNotNull(e.getMessage());
            }
        }
        Assert.areEqual(0, filesOn(a.reference).size());
        Assert.isNull(lead(a.reference).Proof_Type__c);
    }

    @IsTest
    static void refusesASubmittedApplication() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
        }
        update as system new Lead(Id = lead(a.reference).Id, Application_Status__c = 'Submitted');
        System.runAs(guest()) {
            refused(a.reference, a.resumeCode, 'ID document', PNG, null, null);
        }
    }

    @IsTest
    static void stopsAfterTooManyReTakes() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
        }
        update as system new Lead(Id = lead(a.reference).Id, Document_Uploads__c = CoinitDocumentController.MAX_UPLOADS - 1);
        System.runAs(guest()) {
            uploadId(a);
            refused(a.reference, a.resumeCode, 'ID document', PNG, null, null);
        }
        Assert.areEqual(1, filesOn(a.reference).size());
    }

    @IsTest
    static void theCleanupDeletesAGuestsFiles() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
            uploadId(a);
            uploadProof(a, 'bill.png', CoinitDocumentController.today(), TYPED);
        }
        Id applicant = lead(a.reference).Id;
        update as system new Lead(Id = applicant, Application_Saved_At__c = System.now().addDays(-31));

        Test.startTest();
        Database.executeBatch(new CoinitApplicationCleanup());
        Test.stopTest();

        Assert.areEqual(0, [SELECT COUNT() FROM Attachment WHERE ParentId = :applicant WITH SYSTEM_MODE]);
    }

    @IsTest
    static void aProofAddedBeforeTheAddressGetsNoPlaceholderAndNoFalseMismatch() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
            uploadId(a);
            uploadProof(a, 'bill.png', CoinitDocumentController.today(), null);
        }
        Assert.isNull(lead(a.reference).Proof_Address_Read__c);
        System.runAs(guest()) {
            CoinitApplicationController.saveAddress(a.reference, a.resumeCode, '4 Sample Lane', 'Demo Park', 'Sampleton', 'Gauteng', '0001');
        }
        Assert.areEqual('4 Sample Lane, Demo Park, Sampleton, Gauteng, 0001', lead(a.reference).Proof_Address_Read__c);
        Assert.areEqual('match', CoinitIdCheckController.getView(lead(a.reference).Id).addressResult);
    }

    @IsTest
    static void anOldPlaceholderReadIsReplacedWhenTheAddressIsSaved() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
            uploadProof(a, 'bill.png', CoinitDocumentController.today(), TYPED);
        }
        Lead l = lead(a.reference);
        l.Proof_Address_Read__c = CoinitAddressMock.NOT_TYPED;
        update as system l;
        System.runAs(guest()) {
            CoinitApplicationController.saveAddress(a.reference, a.resumeCode, '4 Sample Lane', 'Demo Park', 'Sampleton', 'Gauteng', '0001');
        }
        Assert.areEqual('4 Sample Lane, Demo Park, Sampleton, Gauteng, 0001', lead(a.reference).Proof_Address_Read__c);
    }

    @IsTest
    static void aMismatchReadIsKeptWhenTheAddressIsSaved() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
            uploadProof(a, 'mismatch.png', CoinitDocumentController.today(), null);
            CoinitApplicationController.saveAddress(a.reference, a.resumeCode, '4 Sample Lane', 'Demo Park', 'Sampleton', 'Gauteng', '0001');
        }
        Assert.areEqual(CoinitAddressMock.MISMATCH, lead(a.reference).Proof_Address_Read__c);
    }

    @IsTest
    static void missingPhotosAreNamed() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
        }
        Id leadId = lead(a.reference).Id;
        Assert.areEqual('Please add your ID photo and your proof of address before you submit.', CoinitDocumentController.missingPhotos(leadId));
        System.runAs(guest()) {
            uploadId(a);
        }
        Assert.areEqual('Please add your proof of address before you submit.', CoinitDocumentController.missingPhotos(leadId));
        System.runAs(guest()) {
            uploadProof(a, 'bill.png', CoinitDocumentController.today(), TYPED);
        }
        Assert.isNull(CoinitDocumentController.missingPhotos(leadId));
    }

    @IsTest
    static void aPdfIsAcceptedForTheIdDocumentAndTheProof() {
        CoinitApplicationController.Started a;
        CoinitDocumentController.Received proof;
        System.runAs(guest()) {
            a = start();
            CoinitDocumentController.upload(a.reference, a.resumeCode, 'ID document', 'id.pdf', PDF, null, null, null);
            proof = CoinitDocumentController.upload(a.reference, a.resumeCode, 'Proof of address', 'statement.pdf', PDF, 'Bank statement', CoinitDocumentController.today(), TYPED);
            CoinitDocumentController.Status saved = CoinitDocumentController.status(a.reference, a.resumeCode);
            Assert.isTrue(saved.hasId);
            Assert.isTrue(saved.hasAddress);
        }
        Assert.areEqual('4 Sample Lane, Demo Park, Sampleton, 0001', proof.readAddress);
        List<Attachment> files = filesOn(a.reference);
        Assert.areEqual(2, files.size());
        for (Attachment f : files) {
            Assert.areEqual('application/pdf', f.ContentType);
        }
        Assert.isNull(CoinitDocumentController.missingPhotos(lead(a.reference).Id));
        // The officer panel gets the file name ending .pdf, and a link, not a picture.
        CoinitIdCheckController.View view = CoinitIdCheckController.getView(lead(a.reference).Id);
        Assert.isTrue(view.photoIsPdf);
        Assert.isTrue(view.proofIsPdf);
        Assert.isTrue(view.proofTitle.endsWith('.pdf'), view.proofTitle);
        Assert.isNotNull(view.proofUrl);
    }

    @IsTest
    static void aPdfNamedMismatchGivesADifferentRead() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
            CoinitDocumentController.Received r = CoinitDocumentController.upload(a.reference, a.resumeCode, 'Proof of address', 'mismatch.pdf', PDF, 'Bill', CoinitDocumentController.today(), TYPED);
            Assert.areEqual(CoinitAddressMock.MISMATCH, r.readAddress);
        }
        Assert.areEqual(CoinitAddressMock.MISMATCH, lead(a.reference).Proof_Address_Read__c);
    }

    @IsTest
    static void aReTakeWithAPdfReplacesAPhoto() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
            uploadId(a);
            CoinitDocumentController.upload(a.reference, a.resumeCode, 'ID document', 'id.pdf', PDF, null, null, null);
        }
        List<Attachment> files = filesOn(a.reference);
        Assert.areEqual(1, files.size());
        Assert.areEqual('application/pdf', files[0].ContentType);
    }

    @IsTest
    static void aTextFileAndOtherTypesAreStillRefused() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
            for (String docType : new List<String>{ 'ID document', 'Proof of address' }) {
                try {
                    CoinitDocumentController.upload(a.reference, a.resumeCode, docType, 'notes.txt', TXT, 'Bill', CoinitDocumentController.today(), null);
                    Assert.fail('a text file should be refused');
                } catch (AuraHandledException e) {
                    Assert.isTrue(e.getMessage().contains('PDF'), e.getMessage());
                }
            }
            // A text file given a .pdf name, and a zip header, are refused too: only the content counts.
            refused(a.reference, a.resumeCode, 'ID document', TXT, null, null);
            refused(a.reference, a.resumeCode, 'ID document', EncodingUtil.base64Encode(Blob.valueOf('PK\u0003\u0004zip')), null, null);
        }
        Assert.areEqual(0, filesOn(a.reference).size());
    }

    @IsTest
    static void aPdfLargerThanTheLimitIsRefusedAndOneAtTheLimitIsKept() {
        CoinitApplicationController.Started a;
        System.runAs(guest()) {
            a = start();
            // A small stand-in for 1.5 MB, so the test does not run out of heap: the limit is the same check.
            CoinitDocumentController.maxPdfChars = 4000;
            CoinitDocumentController.maxChars = 400;
            String atLimit = 'JVBERi0x' + 'A'.repeat(4000 - 8);
            String over = 'JVBERi0x' + 'A'.repeat(4000 - 8 + 4);
            // Over the image limit but a PDF: fine.
            CoinitDocumentController.upload(a.reference, a.resumeCode, 'ID document', 'big.pdf', atLimit, null, null, null);
            try {
                CoinitDocumentController.upload(a.reference, a.resumeCode, 'ID document', 'bigger.pdf', over, null, null, null);
                Assert.fail('an oversized PDF should be refused');
            } catch (AuraHandledException e) {
                Assert.isTrue(e.getMessage().contains('too large') && e.getMessage().contains('1.5 MB'), e.getMessage());
            }
            // An image over its own, smaller, limit is still refused.
            try {
                CoinitDocumentController.upload(a.reference, a.resumeCode, 'ID document', 'big.png', 'iVBORw0K' + 'A'.repeat(600), null, null, null);
                Assert.fail('an oversized photo should be refused');
            } catch (AuraHandledException e) {
                Assert.isTrue(e.getMessage().contains('too large'), e.getMessage());
            }
        }
        Assert.areEqual('application/pdf', filesOn(a.reference)[0].ContentType);
    }

    @IsTest
    static void theLimitsAreOnePointFiveMegabytesOfPdfAndTwoMillionCharactersOfPhoto() {
        // 1.5 MB of bytes is 2,000,000 base64 characters (the synchronous heap is 6 MB; owner decision 2026-12-12).
        Assert.areEqual(2000000, CoinitDocumentController.maxPdfChars);
        Assert.areEqual(2000000, CoinitDocumentController.maxChars);
    }
}

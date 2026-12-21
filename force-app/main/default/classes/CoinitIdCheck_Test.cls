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

    private static Lead applicant(String read) {
        Lead l = new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'C', Email = 'a@example.com', ID_Number__c = '9004129999085',
            Home_Street__c = '12 Example Street', Home_Suburb__c = 'Sampleville', Home_City__c = 'Cape Town', Home_Province__c = 'Western Cape',
            Home_Postal_Code__c = '8001', Proof_Type__c = 'Bill', Proof_Date__c = Date.newInstance(2026, 11, 5), Proof_Address_Read__c = read);
        insert l;
        return l;
    }

    @IsTest
    static void addressMatchesFromTheLeadAndTheApplicationForm() {
        Lead l = applicant('12 EXAMPLE STREET, Sampleville, Cape Town, Western Cape, 8001');
        Attachment id = new Attachment(ParentId = l.Id, Name = 'id.png', Description = 'ID document', Body = Blob.valueOf('x'));
        Attachment proof = new Attachment(ParentId = l.Id, Name = 'proof.png', Description = 'Proof of address', Body = Blob.valueOf('y'));
        insert new List<Attachment>{ id, proof };
        ApplicationForm form = new ApplicationForm(LeadId = l.Id, UsageType = 'Onboarding');
        insert form;
        for (Id recordId : new List<Id>{ l.Id, form.Id }) {
            CoinitIdCheckController.View v = CoinitIdCheckController.getView(recordId);
            Assert.areEqual('match', v.addressResult);
            Assert.areEqual('12 Example Street, Sampleville, Cape Town, Western Cape, 8001', v.typedAddress);
            Assert.areEqual(l.Proof_Address_Read__c, v.readAddress);
            Assert.areEqual('Bill', v.proofType);
            Assert.areEqual('5 November 2026', v.proofDate);
            Assert.areEqual('/servlet/servlet.FileDownload?file=' + proof.Id, v.proofUrl);
            Assert.areEqual('/servlet/servlet.FileDownload?file=' + id.Id, v.photoUrl);
            Assert.areEqual('Details match the Home Affairs record', v.verdict);
        }
    }

    @IsTest
    static void addressMismatchAsksForACheck() {
        Lead l = applicant(CoinitAddressMock.read('{"street":"12 Example Street"}', 'mismatch.jpg'));
        ApplicationForm form = new ApplicationForm(LeadId = l.Id, UsageType = 'Onboarding');
        insert form;
        for (Id recordId : new List<Id>{ l.Id, form.Id }) {
            CoinitIdCheckController.View v = CoinitIdCheckController.getView(recordId);
            Assert.areEqual('mismatch', v.addressResult);
            Assert.areEqual('Check needed: 1 difference', v.verdict);
        }
        l.ID_Number__c = '123';
        update l;
        Assert.areEqual('No record found for this ID number. Proof of address does not match', CoinitIdCheckController.getView(l.Id).verdict);
    }

    @IsTest
    static void nothingToCompareIsNotAMatch() {
        Lead noProof = applicant(null);
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(noProof.Id);
        Assert.areEqual('none', v.addressResult);
        Assert.isNull(v.proofUrl);
        Assert.areEqual('Details match the Home Affairs record', v.verdict);
        Lead older = new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'C', ID_Number__c = '9004129999085', Proof_Address_Read__c = 'Somewhere');
        insert older;
        v = CoinitIdCheckController.getView(older.Id);
        Assert.areEqual('none', v.addressResult);
        Assert.isNull(v.typedAddress);
        Assert.isNull(v.proofDate);
    }

    @IsTest
    static void longAddressesAreCutLikeTheSimulatedRead() {
        Lead l = applicant(null);
        l.Home_Street__c = 'a'.repeat(120);
        l.Home_Suburb__c = 'b'.repeat(80);
        l.Home_City__c = 'c'.repeat(80);
        l.Proof_Address_Read__c = CoinitAddressMock.read(JSON.serialize(new Map<String, String>{ 'street' => l.Home_Street__c,
            'suburb' => l.Home_Suburb__c, 'city' => l.Home_City__c, 'province' => l.Home_Province__c, 'postalCode' => l.Home_Postal_Code__c }), 'proof.jpg');
        update l;
        Assert.areEqual('match', CoinitIdCheckController.getView(l.Id).addressResult);
    }

    @IsTest
    static void theViewCarriesTheDuplicateFlagForTheBanner() {
        Lead flagged = new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'C', Email = 'f@example.com', ID_Number__c = '9004129999085',
            Application_Ref__c = 'CI-2026-777002', Possible_Duplicate__c = true, Duplicate_Of__c = 'CI-2026-777001');
        Lead plain = new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'C', Email = 'p@example.com', ID_Number__c = '9004129999085',
            Application_Ref__c = 'CI-2026-777001');
        insert new List<Lead>{ flagged, plain };
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(flagged.Id);
        Assert.isTrue(v.possibleDuplicate);
        Assert.areEqual('CI-2026-777001', v.duplicateOf);
        CoinitIdCheckController.View clean = CoinitIdCheckController.getView(plain.Id);
        Assert.isFalse(clean.possibleDuplicate);
        Assert.isNull(clean.duplicateOf);
        // The same flag shows from the Application Form page.
        ApplicationForm form = new ApplicationForm(LeadId = flagged.Id, UsageType = 'Onboarding');
        insert form;
        Assert.areEqual('CI-2026-777001', CoinitIdCheckController.getView(form.Id).duplicateOf);
    }

    @IsTest
    static void aPdfIsFlaggedSoThePanelOpensItInsteadOfShowingAPicture() {
        Lead l = applicant('12 Example Street, Sampleville, Cape Town, Western Cape, 8001');
        insert new List<Attachment>{
            new Attachment(ParentId = l.Id, Name = 'ID document - CI-1.png', Description = 'ID document', Body = Blob.valueOf('x')),
            new Attachment(ParentId = l.Id, Name = 'Proof of address - CI-1.pdf', Description = 'Proof of address', Body = Blob.valueOf('y'))
        };
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(l.Id);
        Assert.isFalse(v.photoIsPdf);
        Assert.isTrue(v.proofIsPdf);
        Assert.isNotNull(v.proofUrl);
        Assert.isTrue(v.proofTitle.endsWith('.pdf'));
    }

    // Made-up address from CoinitAddressMock; ID number ends 9999 (demo rule).
    private static Lead durban(String read) {
        Lead l = new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'C', Email = 'rows@example.com', ID_Number__c = '9004129999085',
            Home_Street__c = '22 Marulamist Avenue', Home_Suburb__c = 'Pebblecrest', Home_City__c = 'Durban', Home_Province__c = 'KwaZulu-Natal',
            Home_Postal_Code__c = '4999', Proof_Type__c = 'Bill', Proof_Date__c = Date.newInstance(2026, 12, 10), Proof_Address_Read__c = read);
        insert l;
        return l;
    }

    private static String results(List<CoinitIdCheckController.Row> rows) {
        List<String> out = new List<String>();
        for (CoinitIdCheckController.Row r : rows) {
            out.add(r.label + '=' + r.result);
        }
        return String.join(out, ';');
    }

    @IsTest
    static void addressIsComparedOneRowPerField() {
        Lead l = durban('22 Marulamist Avenue, Pebblecrest, Durban, KwaZulu-Natal, 4999');
        ApplicationForm form = new ApplicationForm(LeadId = l.Id, UsageType = 'Onboarding');
        insert form;
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(form.Id);
        Assert.areEqual('match', v.addressResult);
        Assert.areEqual('Street=match;Suburb=match;City=match;Province=match;Postal code=match', results(v.addressRows));
        List<String> read = new List<String>();
        for (CoinitIdCheckController.Row r : v.addressRows) {
            Assert.areEqual(r.given, r.official);
            read.add(r.official);
        }
        Assert.areEqual('22 Marulamist Avenue|Pebblecrest|Durban|KwaZulu-Natal|4999', String.join(read, '|'));
        Assert.areEqual('10 December 2026', v.proofDate);
        Assert.areEqual('Details match the Home Affairs record', v.verdict);
        Assert.isTrue(v.matches);
    }

    @IsTest
    static void equalIdDetailsAreTickedButDoNotChangeTheVerdict() {
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(durban('22 Marulamist Avenue, Pebblecrest, Durban, KwaZulu-Natal, 4999').Id);
        Assert.areEqual('First name=match;Last name=match;ID number=match;Date of birth=match;Gender=match;Citizenship=match', results(v.rows));
        Lead other = new Lead(FirstName = 'Lerato', LastName = 'Mokoena', Company = 'C', Email = 'o@example.com', ID_Number__c = '9201189998086');
        insert other;
        CoinitIdCheckController.View checked = CoinitIdCheckController.getView(other.Id);
        Assert.isTrue(checked.verdict.startsWith('Check needed'), checked.verdict);
        Assert.isFalse(checked.matches);
    }

    @IsTest
    static void onlyTheFieldThatDiffersIsMarked() {
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(durban('22 Marulamist Avenue, Pebblecrest, Pinetown, KwaZulu-Natal, 4999').Id);
        Assert.areEqual('mismatch', v.addressResult);
        Assert.areEqual('Street=match;Suburb=match;City=mismatch;Province=match;Postal code=match', results(v.addressRows));
        Assert.areEqual('Pinetown', v.addressRows[2].official);
        Assert.areEqual('Check needed: 1 difference', v.verdict);
    }

    @IsTest
    static void theSimulatedMismatchReadIsSplitByShape() {
        Lead l = durban(CoinitAddressMock.read('{}', 'mismatch.jpg'));
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(l.Id);
        Assert.areEqual('mismatch', v.addressResult);
        Assert.areEqual('Street=mismatch;Suburb=mismatch;City=mismatch;Province=mismatch;Postal code=mismatch', results(v.addressRows));
        Assert.areEqual('98 Placeholder Road', v.addressRows[0].official);
        Assert.areEqual('Mockville', v.addressRows[1].official);
        Assert.areEqual('Testburg', v.addressRows[2].official);
        Assert.isNull(v.addressRows[3].official);
        Assert.areEqual('0002', v.addressRows[4].official);
    }

    @IsTest
    static void blankFieldsAndCommasDoNotShiftTheRows() {
        Lead l = durban(null);
        l.Home_Street__c = 'Unit 4, 22 Marulamist Avenue';
        l.Home_Suburb__c = null;
        l.Proof_Address_Read__c = 'unit 4, 22 Marulamist Avenue, Durban, KwaZulu-Natal, 4999';
        update l;
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(l.Id);
        Assert.areEqual('match', v.addressResult);
        Assert.areEqual('Street=match;Suburb=info;City=match;Province=match;Postal code=match', results(v.addressRows));
        Assert.areEqual('unit 4, 22 Marulamist Avenue', v.addressRows[0].official);
        Assert.isNull(v.addressRows[1].given);
    }

    @IsTest
    static void noProofReadGivesRowsWithoutMarks() {
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(durban(null).Id);
        Assert.areEqual('none', v.addressResult);
        Assert.areEqual('Street=info;Suburb=info;City=info;Province=info;Postal code=info', results(v.addressRows));
        Assert.areEqual('Durban', v.addressRows[2].given);
        Assert.isNull(v.addressRows[2].official);
    }
}

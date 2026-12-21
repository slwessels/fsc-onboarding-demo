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
    static void theStrictReadRejectsBadIds() {
        for (String bad : new List<String>{ null, '', '123', '900412999908', '90041299990860', 'abcdefghijklm', '9013329999087', '9002309999085' }) {
            System.assert(!CoinitIdNumber.parse(bad).valid, 'should be invalid: ' + bad);
        }
    }

    @IsTest
    static void theCheckDigitAndTheCitizenshipDigitDoNotMakeAnIdInvalid() {
        CoinitIdNumber wrongCheckDigit = CoinitIdNumber.parse('9004129999086');
        Assert.isTrue(wrongCheckDigit.valid);
        Assert.areEqual(Date.newInstance(1990, 4, 12), wrongCheckDigit.birthDate);
        Assert.areEqual('Male', wrongCheckDigit.gender);
        Assert.areEqual('South African citizen', wrongCheckDigit.citizenship);
        Assert.areEqual('Permanent resident', CoinitIdNumber.parse('9004129999184').citizenship);
        CoinitIdNumber unknown = CoinitIdNumber.parse('9004129999887');
        Assert.isTrue(unknown.valid);
        Assert.areEqual('Not stated', unknown.citizenship);
    }

    @IsTest
    static void demoSequencesStillFlagWithAWrongCheckDigit() {
        Lead surname = new Lead(FirstName = 'Lerato', LastName = 'Mokoena', Company = 'C', Email = 's@example.com', ID_Number__c = '9201189998087');
        Lead deceased = new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'C', Email = 'd@example.com', ID_Number__c = '7811029997081');
        insert new List<Lead>{ surname, deceased };
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(surname.Id);
        Assert.areEqual('Check needed: 1 difference', v.verdict);
        Assert.areEqual('Mokoena-Dlamini', v.official.lastName);
        Assert.isFalse(v.matches);
        v = CoinitIdCheckController.getView(deceased.Id);
        Assert.areEqual('Check needed: 1 difference', v.verdict);
        Assert.isTrue(v.official.deceased);
        Assert.isFalse(v.matches);
    }

    @IsTest
    static void mockHomeAffairsFollowsTheDemoRules() {
        CoinitHomeAffairsMock.Record ok = CoinitHomeAffairsMock.lookup('9004129999085', 'Thandi', 'Demo');
        System.assertEquals('Found', ok.status);
        System.assertEquals('Demo', ok.lastName);
        System.assert(ok.portrait.startsWith('data:image/svg+xml;base64,'));
        System.assertEquals('Dlamini', CoinitHomeAffairsMock.lookup('9201189998086', '', '').lastName);
        System.assertEquals(true, CoinitHomeAffairsMock.lookup('7811029997080', 'P', 'V').deceased);
        System.assertEquals('Found', CoinitHomeAffairsMock.lookup('123', 'A', 'B').status);
        System.assertEquals('Not found', CoinitHomeAffairsMock.lookup('', 'A', 'B').status);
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
        // An impossible ID number is found, but the address still differs.
        l.ID_Number__c = '9013129999086';
        update l;
        Assert.areEqual('Check needed: 1 difference', CoinitIdCheckController.getView(l.Id).verdict);
        l.ID_Number__c = null;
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

    @IsTest
    static void theDetailsCardsGetWhatTheCustomerGave() {
        Lead l = durban('22 Marulamist Avenue, Pebblecrest, Durban, KwaZulu-Natal, 4999');
        l.MobilePhone = '+27825550101';
        l.Application_Account_Type__c = 'Savings';
        l.Tax_Residencies__c = 'South Africa | Tax number: ******1234 (looked up, ref L-ABC123)\nNamibia | No tax number, reason A';
        update l;
        ApplicationForm form = new ApplicationForm(LeadId = l.Id, UsageType = 'Onboarding');
        insert form;
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(form.Id);
        Assert.areEqual('rows@example.com', v.email);
        Assert.areEqual('+27825550101', v.mobile);
        Assert.areEqual('Savings', v.accountType);
        Assert.areEqual(new List<String>{ 'South Africa | Tax number: ******1234 (looked up, ref L-ABC123)', 'Namibia | No tax number, reason A' }, v.taxResidency);
        Assert.areEqual('12 April 1990', v.birthDate);
        Assert.areEqual('Male', v.gender);
        Assert.areEqual('South African citizen', v.citizenship);
        Assert.areEqual('*********9085', v.maskedId);
        Assert.isFalse(JSON.serialize(v).contains('9004129999085'), 'The full ID number must never reach the page');
        // The new fields are display only.
        Assert.areEqual('Details match the Home Affairs record', v.verdict);
        Assert.isTrue(v.matches);
        Assert.areEqual('match', v.addressResult);
        Assert.areEqual(6, v.rows.size());
    }

    @IsTest
    static void blankDetailsStayBlankAndDoNotChangeTheVerdict() {
        Lead l = new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'C', ID_Number__c = '9004129999085');
        insert l;
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(l.Id);
        Assert.isNull(v.email);
        Assert.isNull(v.accountType);
        Assert.isTrue(v.taxResidency.isEmpty());
        Assert.isTrue(v.matches);
        Assert.areEqual('Details match the Home Affairs record', v.verdict);
        l.ID_Number__c = null;
        update l;
        v = CoinitIdCheckController.getView(l.Id);
        Assert.areEqual('', v.maskedId);
        Assert.isNull(v.birthDate);
        Assert.isNull(v.gender);
        Assert.isNull(v.citizenship);
        Assert.isFalse(v.matches);
        Assert.areEqual('No record found for this ID number', v.verdict);
    }

    @IsTest
    static void aTaxNumberStoredInFullIsMaskedForThePage() {
        Lead l = durban(null);
        l.Tax_Residencies__c = 'South Africa | Tax number: DEMO-0001\nNamibia | Tax number: 12';
        update l;
        Assert.areEqual(new List<String>{ 'South Africa | Tax number: *****0001', 'Namibia | Tax number: *****' },
            CoinitIdCheckController.getView(l.Id).taxResidency);
    }

    private static List<String> given(List<CoinitIdCheckController.Row> rows) {
        List<String> out = new List<String>();
        for (CoinitIdCheckController.Row r : rows) {
            out.add(r.given);
        }
        return out;
    }

    private static final String NO_MARKS = 'First name=info;Last name=info;ID number=info;Date of birth=info;Gender=info;Citizenship=info';

    private static final String ALL_TICKS = 'First name=match;Last name=match;ID number=match;Date of birth=match;Gender=match;Citizenship=match';

    private static void assertNoRecord(CoinitIdCheckController.View v) {
        Assert.areEqual(NO_MARKS, results(v.rows), 'No tick and no cross without a record');
        for (CoinitIdCheckController.Row r : v.rows) {
            Assert.areEqual('No record', r.official, r.label);
        }
        Assert.areEqual('No record found for this ID number', v.verdict);
        Assert.isFalse(v.matches);
    }

    @IsTest
    static void noRecordStillShowsWhatTheCustomerGave() {
        Lead l = durban('22 Marulamist Avenue, Pebblecrest, Durban, KwaZulu-Natal, 4999');
        l.ID_Number__c = null;
        update l;
        ApplicationForm form = new ApplicationForm(LeadId = l.Id, UsageType = 'Onboarding');
        insert form;
        for (Id recordId : new List<Id>{ l.Id, form.Id }) {
            CoinitIdCheckController.View v = CoinitIdCheckController.getView(recordId);
            assertNoRecord(v);
            Assert.areEqual(new List<String>{ 'Thandi', 'Demo', 'Not given', 'Not available', 'Not available', 'Not available' }, given(v.rows));
            // The address check does not depend on the Home Affairs record.
            Assert.areEqual('Street=match;Suburb=match;City=match;Province=match;Postal code=match', results(v.addressRows));
        }
    }

    @IsTest
    static void noRecordSaysWhatWasNotGiven() {
        Lead l = new Lead(LastName = 'Demo', Company = 'C');
        insert l;
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(l.Id);
        assertNoRecord(v);
        Assert.areEqual(new List<String>{ 'Not given', 'Demo', 'Not given', 'Not available', 'Not available', 'Not available' }, given(v.rows));
    }

    /** Six ticks and a green verdict; both columns and the ID capture card show the same values, never the full ID number. */
    private static void assertGreen(String idNumber, String masked, Date birthDate, Boolean corrected, String gender, String citizenship) {
        Lead l = new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'C', ID_Number__c = idNumber);
        insert l;
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(l.Id);
        String suffix = corrected ? ' (simulated correction)' : '';
        List<String> want = new List<String>{ 'Thandi', 'Demo', masked, birthDate.format() + suffix, gender, citizenship };
        Assert.areEqual(ALL_TICKS, results(v.rows), idNumber);
        Assert.areEqual(want, given(v.rows), idNumber);
        for (Integer i = 0; i < want.size(); i++) {
            Assert.areEqual(want[i], v.rows[i].official, idNumber);
        }
        Assert.areEqual('Details match the Home Affairs record', v.verdict, idNumber);
        Assert.isTrue(v.matches, idNumber);
        Assert.areEqual(masked, v.maskedId, idNumber);
        Assert.areEqual(DateTime.newInstance(birthDate, Time.newInstance(12, 0, 0, 0)).format('d MMMM yyyy') + suffix, v.birthDate, idNumber);
        Assert.areEqual(gender, v.gender, idNumber);
        Assert.areEqual(citizenship, v.citizenship, idNumber);
        for (String shown : new List<String>{ v.maskedId, v.rows[2].given, v.rows[2].official }) {
            Assert.isFalse(shown.contains(idNumber), 'The full ID number must never reach the page');
        }
        // One to four digits can also be part of a date or a picture, so the whole page is searched for longer values only.
        if (idNumber.length() > 4) {
            Assert.isFalse(JSON.serialize(v).contains(idNumber), 'The full ID number must never reach the page');
        }
    }

    @IsTest
    static void anImpossibleDateIsFoundWithTheNearestRealDate() {
        String sa = 'South African citizen';
        assertGreen('9013129999086', '*********9086', Date.newInstance(1990, 12, 12), true, 'Male', sa); // month 13
        assertGreen('9000129999086', '*********9086', Date.newInstance(1990, 1, 12), true, 'Male', sa); // month 0
        assertGreen('9004319999086', '*********9086', Date.newInstance(1990, 4, 30), true, 'Male', sa); // 31 April
        assertGreen('9002309999085', '*********9085', Date.newInstance(1990, 2, 28), true, 'Male', sa); // 30 February
        assertGreen('9004009999086', '*********9086', Date.newInstance(1990, 4, 1), true, 'Male', sa); // day 0
        assertGreen('9213999999086', '*********9086', Date.newInstance(1992, 12, 31), true, 'Male', sa); // month 13 and day 99
    }

    @IsTest
    static void theWrongLengthIsFound() {
        assertGreen('123', '*********', Date.newInstance(2012, 1, 1), true, 'Not stated', 'Not stated');
        assertGreen('9004', '*********', Date.newInstance(1990, 4, 1), true, 'Not stated', 'Not stated');
        assertGreen('9', '*********', Date.newInstance(1990, 1, 1), true, 'Not stated', 'Not stated');
        // The date is whole, so it is not a correction.
        assertGreen('9004129999', '*********9999', Date.newInstance(1990, 4, 12), false, 'Male', 'Not stated');
        // Too long (the Lead field cannot hold it, so ask the register directly): the first 13 digits count.
        CoinitHomeAffairsMock.Record tooLong = CoinitHomeAffairsMock.lookup('900412999908599', 'Thandi', 'Demo');
        Assert.areEqual('Found', tooLong.status);
        Assert.areEqual(Date.newInstance(1990, 4, 12), tooLong.birthDate);
        Assert.areEqual('Male', tooLong.gender);
        Assert.areEqual('South African citizen', tooLong.citizenship);
        Assert.areEqual('Dlamini', CoinitHomeAffairsMock.lookup('920118999808699', 'Lerato', null).lastName);
    }

    @IsTest
    static void textOnlyIsFound() {
        assertGreen('unknown', '*********nown', Date.newInstance(1990, 1, 1), true, 'Not stated', 'Not stated');
    }

    @IsTest
    static void theLenientReadUsesTheDigitsOnlyAndNothingFromABlank() {
        CoinitIdNumber spaced = CoinitIdNumber.lenient('900412-9999 085');
        Assert.isTrue(spaced.valid);
        Assert.isFalse(spaced.dateCorrected);
        Assert.areEqual(Date.newInstance(1990, 4, 12), spaced.birthDate);
        Assert.areEqual(9999, spaced.sequence);
        for (String blank : new List<String>{ null, '', '   ' }) {
            CoinitIdNumber none = CoinitIdNumber.lenient(blank);
            Assert.isFalse(none.valid);
            Assert.isNull(none.birthDate);
            Assert.isNull(none.gender);
            Assert.isNull(none.citizenship);
            Assert.areEqual('Not found', CoinitHomeAffairsMock.lookup(blank, 'A', 'B').status);
        }
    }

    @IsTest
    static void aShortIdIsNeverShownInFull() {
        Assert.areEqual('', CoinitIdNumber.mask(null));
        Assert.areEqual('*********', CoinitIdNumber.mask('123'));
        Assert.areEqual('*********', CoinitIdNumber.mask('1234'));
        Assert.areEqual('*********2345', CoinitIdNumber.mask('12345'));
    }

    @IsTest
    static void demoSequencesStillFlagWithAnImpossibleDate() {
        Lead surname = new Lead(FirstName = 'Lerato', LastName = 'Mokoena', Company = 'C', Email = 's@example.com', ID_Number__c = '9213189998086');
        Lead deceased = new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'C', Email = 'd@example.com', ID_Number__c = '7811319997080');
        insert new List<Lead>{ surname, deceased };
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(surname.Id);
        Assert.areEqual('Check needed: 1 difference', v.verdict);
        Assert.areEqual('First name=match;Last name=mismatch;ID number=match;Date of birth=match;Gender=match;Citizenship=match', results(v.rows));
        Assert.areEqual('Mokoena-Dlamini', v.rows[1].official);
        Assert.isFalse(v.matches);
        v = CoinitIdCheckController.getView(deceased.Id);
        Assert.areEqual('Check needed: 1 difference', v.verdict);
        Assert.areEqual(ALL_TICKS + ';Status=mismatch', results(v.rows));
        Assert.isFalse(v.matches);
    }

    @IsTest
    static void aWrongCheckDigitIsFoundAndGreen() {
        Lead l = durban('22 Marulamist Avenue, Pebblecrest, Durban, KwaZulu-Natal, 4999');
        l.ID_Number__c = '9004129999086';
        update l;
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(l.Id);
        Assert.areEqual(ALL_TICKS, results(v.rows));
        Assert.areEqual('Details match the Home Affairs record', v.verdict);
        Assert.isTrue(v.matches);
        Assert.isFalse(JSON.serialize(v).contains('9004129999086'), 'The full ID number must never reach the page');
    }

    @IsTest
    static void anUnknownCitizenshipDigitIsNotStatedAndGreen() {
        // 2 and 8 are not known citizenship digits. Both sides say so, so it is not a difference.
        Lead l = new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'C', ID_Number__c = '9004129999283');
        insert l;
        CoinitIdCheckController.View v = CoinitIdCheckController.getView(l.Id);
        Assert.areEqual(new List<String>{ 'Thandi', 'Demo', '*********9283', Date.newInstance(1990, 4, 12).format(), 'Male', 'Not stated' }, given(v.rows));
        for (String idNumber : new List<String>{ '9004129999283', '9004129999887' }) {
            l.ID_Number__c = idNumber;
            update l;
            v = CoinitIdCheckController.getView(l.Id);
            Assert.areEqual(ALL_TICKS, results(v.rows), idNumber);
            Assert.areEqual('Not stated', v.rows[5].given);
            Assert.areEqual('Not stated', v.rows[5].official);
            Assert.areEqual('Not stated', v.citizenship);
            Assert.areEqual('Details match the Home Affairs record', v.verdict);
            Assert.isTrue(v.matches);
        }
    }
}

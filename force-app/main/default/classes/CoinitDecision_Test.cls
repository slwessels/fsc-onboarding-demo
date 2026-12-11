@IsTest
private class CoinitDecision_Test {
    private static final String ID_OK = '9004129999085';

    /** A site applicant. The Lead stays 'In progress' so the record-triggered flow that makes a form on submit does not add a second set of records.
     *  Lead (Company is the person's name, as the site sets it), form, profile, line and sample checks. */
    private static ApplicationForm siteForm(String email, String productName, Decimal deposit, String screening, String risk) {
        Lead l = new Lead(FirstName = 'Thandi', LastName = 'Demo', Company = 'Thandi Demo', Email = email, MobilePhone = '0825550101',
            ID_Number__c = ID_OK, Application_Status__c = 'In progress', Application_Account_Type__c = 'Savings',
            Home_Street__c = '12 Demo Road', Home_City__c = 'Cape Town', Home_Province__c = 'Western Cape', Home_Postal_Code__c = '8001');
        insert l;
        PartyProfile p = new PartyProfile(Name = 'Thandi Demo', FullName = 'Thandi Demo', FirstName = 'Thandi', LastName = 'Demo', LeadId = l.Id,
            Type = 'Individual', PrimaryEmail = email, DateOfBirth = Date.newInstance(1990, 4, 12));
        insert p;
        insert new PartyIdentityVerification(Name = 'Identity check (sample)', PartyProfileId = p.Id, Result = 'Accepted', Status = 'Completed',
            VerificationRequestDate = System.now(), RequestCompletionDate = System.now());
        insert new PartyScreeningSummary(Name = 'Sanctions screening (sample)', PartyProfileId = p.Id, ScreeningDecision = screening, Status = 'Completed',
            ScreeningRequestDate = System.now(), RequestCompletionDate = System.now());
        insert new PartyProfileRisk(Name = 'Risk rating (sample)', PartyProfileId = p.Id, RiskCategory = risk, Type = 'Initial');
        ApplicationForm f = new ApplicationForm(LeadId = l.Id, UsageType = 'DepositOrigination', Stage = 'Submitted', SubmissionDate = Date.today());
        insert f;
        Product2 prod = new Product2(Name = productName, IsActive = true);
        insert prod;
        insert new ApplicationFormProduct(ApplicationFormId = f.Id, ProductId = prod.Id, ApplicantVisibleStatus = 'Submitted', InitialDepositAmount = deposit);
        return f;
    }

    private static ApplicationForm okForm(String email, String productName) {
        return siteForm(email, productName, null, 'Clear', 'Low');
    }

    private static CoinitDecision.Response decide(Id formId, String decision) {
        CoinitDecision.Request r = new CoinitDecision.Request();
        r.applicationFormId = formId;
        r.decision = decision;
        r.reason = 'Documents match (test)';
        return CoinitDecision.decide(new List<CoinitDecision.Request>{ r })[0];
    }

    private static String logOf(Id formId, String subject) {
        List<Task> t = [SELECT Description FROM Task WHERE WhatId = :formId AND Subject = :subject];
        Assert.areEqual(1, t.size());
        return t[0].Description;
    }

    @IsTest
    static void approveCreatesAPersonAccountNotABusinessAccount() {
        ApplicationForm f = okForm('p1@example.com', 'Retail Savings Account');
        CoinitDecision.Response r = decide(f.Id, 'Approve');
        Assert.areEqual('Approved', r.outcome, r.message);
        ApplicationForm after = [SELECT AccountId, Stage, CompletionDate FROM ApplicationForm WHERE Id = :f.Id];
        Account a = [SELECT IsPersonAccount, Name, PersonEmail, PersonBirthdate, PersonMailingCity FROM Account WHERE Id = :after.AccountId];
        Assert.isTrue(a.IsPersonAccount, 'must be a person account');
        Assert.areEqual('Thandi Demo', a.Name);
        Assert.areEqual(Date.newInstance(1990, 4, 12), a.PersonBirthdate);
        Assert.areEqual('Cape Town', a.PersonMailingCity);
        // The Lead company is the person's name: no business account with that name may exist.
        Assert.areEqual(0, [SELECT COUNT() FROM Account WHERE IsPersonAccount = false AND Name = 'Thandi Demo']);
        Assert.areEqual('Approved', after.Stage);
        Assert.areEqual(Date.today(), after.CompletionDate);
    }

    @IsTest
    static void approveLinksProfileOpensTheAccountAndRecordsTheDecision() {
        ApplicationForm f = okForm('p2@example.com', 'Retail Savings Account');
        decide(f.Id, 'Approve');
        Id accId = [SELECT AccountId FROM ApplicationForm WHERE Id = :f.Id].AccountId;
        PartyProfile p = [SELECT AccountId, ReviewDecision, Stage FROM PartyProfile WHERE LeadId = :f.LeadId];
        Assert.areEqual(accId, p.AccountId);
        Assert.areEqual('Accepted', p.ReviewDecision);
        Assert.areEqual('Approved', [SELECT ApplicantVisibleStatus FROM ApplicationFormProduct WHERE ApplicationFormId = :f.Id].ApplicantVisibleStatus);
        List<FinancialAccountParty> owners = [SELECT FinancialAccount.Type, FinancialAccount.Status, Role FROM FinancialAccountParty WHERE AccountId = :accId];
        Assert.areEqual(1, owners.size());
        Assert.areEqual('Savings', owners[0].FinancialAccount.Type);
        Assert.areEqual('Active', owners[0].FinancialAccount.Status);
        Lead l = [SELECT Application_Status__c, Decision_Date__c, Decision_By__c, Decision_Reason__c FROM Lead WHERE Id = :f.LeadId];
        Assert.areEqual('Approved', l.Application_Status__c);
        Assert.areEqual(Date.today(), l.Decision_Date__c);
        Assert.isNotNull(l.Decision_By__c);
        Assert.areEqual('Documents match (test)', l.Decision_Reason__c);
        Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE WhatId = :accId AND Subject LIKE 'Offer an investment product%' AND Status = 'Not Started']);
        Assert.isTrue(logOf(f.Id, 'KYC decision: Approved').contains('Documents match (test)'));
    }

    @IsTest
    static void noDepositMeansZeroBalance() {
        ApplicationForm f = okForm('p3@example.com', 'Retail Savings Account');
        decide(f.Id, 'Approve');
        FinancialAccountBalance b = [SELECT Amount FROM FinancialAccountBalance];
        Assert.areEqual(0, b.Amount);
    }

    @IsTest
    static void aDepositOnTheFormIsKept() {
        ApplicationForm f = siteForm('p4@example.com', 'Retail Savings Account', 250, 'Clear', 'Low');
        decide(f.Id, 'Approve');
        Assert.areEqual(250, [SELECT Amount FROM FinancialAccountBalance].Amount);
    }

    @IsTest
    static void everydayProductOpensACheckingAccount() {
        ApplicationForm f = okForm('p5@example.com', 'Retail Checking Account');
        CoinitDecision.Response r = decide(f.Id, 'Approve');
        Assert.areEqual('Approved', r.outcome, r.message);
        Assert.areEqual('Checking', [SELECT Type FROM FinancialAccount].Type);
        Assert.isTrue(r.accountNumber.startsWith('EVD-'));
    }

    @IsTest
    static void sameEmailAsAPersonAccountStopsWithoutCreatingAnything() {
        insert new Account(FirstName = 'Existing', LastName = 'Person', PersonEmail = 'dup@example.com',
            RecordTypeId = [SELECT Id FROM RecordType WHERE SobjectType = 'Account' AND IsPersonType = true LIMIT 1].Id);
        ApplicationForm f = okForm('DUP@example.com', 'Retail Savings Account');
        CoinitDecision.Response r = decide(f.Id, 'Approve');
        Assert.areEqual('ExistingAccount', r.outcome);
        Assert.isTrue(r.message.contains('Existing Person'));
        Assert.areEqual(1, [SELECT COUNT() FROM Account]);
        Assert.areEqual(0, [SELECT COUNT() FROM FinancialAccount]);
        Assert.areEqual(null, [SELECT AccountId FROM ApplicationForm WHERE Id = :f.Id].AccountId);
        Assert.areEqual('Submitted', [SELECT Stage FROM ApplicationForm WHERE Id = :f.Id].Stage);
        Assert.areEqual('In progress', [SELECT Application_Status__c FROM Lead WHERE Id = :f.LeadId].Application_Status__c);
    }

    @IsTest
    static void aBusinessAccountWithTheSameNameDoesNotBlock() {
        insert new Account(Name = 'Other Business');
        ApplicationForm f = okForm('p6@example.com', 'Retail Savings Account');
        Assert.areEqual('Approved', decide(f.Id, 'Approve').outcome);
    }

    @IsTest
    static void existingCustomerKeepsTheirAccount() {
        Account a = new Account(FirstName = 'Thandi', LastName = 'Mokoena', PersonEmail = 'thandi.m@example.com',
            RecordTypeId = [SELECT Id FROM RecordType WHERE SobjectType = 'Account' AND IsPersonType = true LIMIT 1].Id);
        insert a;
        PartyProfile p = new PartyProfile(Name = 'Thandi Mokoena', FullName = 'Thandi Mokoena', AccountId = a.Id, Type = 'Individual');
        insert p;
        insert new PartyIdentityVerification(Name = 'Identity (sample)', PartyProfileId = p.Id, Result = 'Accepted', Status = 'Completed',
            VerificationRequestDate = System.now(), RequestCompletionDate = System.now());
        insert new PartyScreeningSummary(Name = 'Screening (sample)', PartyProfileId = p.Id, ScreeningDecision = 'Clear', Status = 'Completed',
            ScreeningRequestDate = System.now(), RequestCompletionDate = System.now());
        insert new PartyProfileRisk(Name = 'Risk (sample)', PartyProfileId = p.Id, RiskCategory = 'Low', Type = 'Initial');
        ApplicationForm f = new ApplicationForm(AccountId = a.Id, UsageType = 'DepositOrigination', Stage = 'Submitted', SubmissionDate = Date.today());
        insert f;
        Product2 prod = new Product2(Name = 'Retail Savings Account', IsActive = true);
        insert prod;
        insert new ApplicationFormProduct(ApplicationFormId = f.Id, ProductId = prod.Id, ApplicantVisibleStatus = 'Submitted', InitialDepositAmount = 100);
        CoinitDecision.Response r = decide(f.Id, 'Approve');
        Assert.areEqual('Approved', r.outcome, r.message);
        Assert.areEqual(1, [SELECT COUNT() FROM Account]);
        Assert.areEqual('Approved', [SELECT Stage FROM ApplicationForm WHERE Id = :f.Id].Stage);
        Assert.areEqual(100, [SELECT Amount FROM FinancialAccountBalance].Amount);
        Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE WhatId = :a.Id AND Subject LIKE 'Offer an investment product%']);
    }

    @IsTest
    static void referThenApproveWorksAndAReferralKeepsAnOpenForm() {
        ApplicationForm f = okForm('p7@example.com', 'Retail Savings Account');
        Assert.areEqual('Referred', decide(f.Id, 'Refer').outcome);
        Assert.areEqual('On Hold', [SELECT Stage FROM ApplicationForm WHERE Id = :f.Id].Stage);
        Assert.areEqual('Approved', decide(f.Id, 'Approve').outcome);
    }

    @IsTest
    static void referPutsTheApplicationOnHoldAndCreatesNoAccount() {
        ApplicationForm f = okForm('p8@example.com', 'Retail Savings Account');
        CoinitDecision.Response r = decide(f.Id, 'Refer');
        Assert.areEqual('Referred', r.outcome);
        Assert.areEqual('On Hold', [SELECT Stage FROM ApplicationForm WHERE Id = :f.Id].Stage);
        Assert.areEqual('Need More Info', [SELECT ApplicantVisibleStatus FROM ApplicationFormProduct WHERE ApplicationFormId = :f.Id].ApplicantVisibleStatus);
        Lead l = [SELECT Application_Status__c, Decision_Reason__c, Decision_By__c FROM Lead WHERE Id = :f.LeadId];
        Assert.areEqual('Under review', l.Application_Status__c);
        Assert.areEqual('Documents match (test)', l.Decision_Reason__c);
        Assert.isTrue(logOf(f.Id, 'KYC decision: Referred').contains('Documents match (test)'));
        Assert.areEqual(0, [SELECT COUNT() FROM Account]);
        Assert.areEqual(0, [SELECT COUNT() FROM FinancialAccount]);
        Assert.areEqual(0, [SELECT COUNT() FROM Task WHERE Subject LIKE 'Offer an investment%']);
    }

    @IsTest
    static void identityMismatchBlocksApproval() {
        ApplicationForm f = okForm('p9@example.com', 'Retail Savings Account');
        update new Lead(Id = f.LeadId, FirstName = 'Lerato', LastName = 'Mokoena', ID_Number__c = '9201189998086');
        CoinitDecision.Response r = decide(f.Id, 'Approve');
        Assert.areEqual('NotAllowed', r.outcome);
        Assert.areEqual(0, [SELECT COUNT() FROM Account]);
        Assert.areEqual('Submitted', [SELECT Stage FROM ApplicationForm WHERE Id = :f.Id].Stage);
    }

    @IsTest
    static void screeningNotClearBlocksApproval() {
        ApplicationForm f = siteForm('p10@example.com', 'Retail Savings Account', null, 'Review', 'Low');
        Assert.areEqual('NotAllowed', decide(f.Id, 'Approve').outcome);
        Assert.areEqual(0, [SELECT COUNT() FROM Account]);
    }

    @IsTest
    static void highRiskBlocksApproval() {
        ApplicationForm f = siteForm('p11@example.com', 'Retail Savings Account', null, 'Clear', 'High');
        Assert.areEqual('NotAllowed', decide(f.Id, 'Approve').outcome);
        Assert.areEqual(0, [SELECT COUNT() FROM FinancialAccount]);
    }

    @IsTest
    static void aDecidedFormCannotBeDecidedAgain() {
        ApplicationForm f = okForm('p12@example.com', 'Retail Savings Account');
        Assert.areEqual('Approved', decide(f.Id, 'Approve').outcome);
        Assert.areEqual('Closed', decide(f.Id, 'Approve').outcome);
        Assert.areEqual('Closed', decide(f.Id, 'Refer').outcome);
        Assert.areEqual(1, [SELECT COUNT() FROM FinancialAccount]);
    }

    @IsTest
    static void aFailureRollsEverythingBack() {
        ApplicationForm f = okForm('p13@example.com', 'Retail Savings Account');
        CoinitDecision.failBeforeCommit = true;
        CoinitDecision.Response r = decide(f.Id, 'Approve');
        Assert.areEqual('Error', r.outcome);
        Assert.areEqual(0, [SELECT COUNT() FROM Account]);
        Assert.areEqual(0, [SELECT COUNT() FROM FinancialAccount]);
        Assert.areEqual(0, [SELECT COUNT() FROM Task]);
        Assert.areEqual('Submitted', [SELECT Stage FROM ApplicationForm WHERE Id = :f.Id].Stage);
        Assert.areEqual('In progress', [SELECT Application_Status__c FROM Lead WHERE Id = :f.LeadId].Application_Status__c);
    }

    @IsTest
    static void unknownDecisionIsAnError() {
        ApplicationForm f = okForm('p14@example.com', 'Retail Savings Account');
        Assert.areEqual('Error', decide(f.Id, 'Maybe').outcome);
    }
}

@IsTest
private class CoinitIdentityGate_Test {
    private static ApplicationForm formFor(String first, String last, String idNumber) {
        Lead l = new Lead(FirstName = first, LastName = last, Company = 'C', Email = 'gate@example.com', ID_Number__c = idNumber);
        insert l;
        PartyProfile p = new PartyProfile(Name = first + ' ' + last, FullName = first + ' ' + last, FirstName = first, LastName = last, LeadId = l.Id, Type = 'Individual');
        insert p;
        insert new PartyIdentityVerification(Name = 'Identity (sample)', PartyProfileId = p.Id, Result = 'Accepted', Status = 'Completed',
            VerificationRequestDate = System.now(), RequestCompletionDate = System.now());
        ApplicationForm f = new ApplicationForm(LeadId = l.Id, UsageType = 'DepositOrigination', Stage = 'Submitted', SubmissionDate = Date.today());
        insert f;
        return f;
    }

    private static String result(Id formId) {
        Id leadId = [SELECT LeadId FROM ApplicationForm WHERE Id = :formId].LeadId;
        return [SELECT Result FROM PartyIdentityVerification WHERE PartyProfile.LeadId = :leadId][0].Result;
    }

    private static Boolean viaFlowAction(Id formId) {
        CoinitIdentityGate.Request r = new CoinitIdentityGate.Request();
        r.applicationFormId = formId;
        return CoinitIdentityGate.sync(new List<CoinitIdentityGate.Request>{ r })[0].approvalAllowed;
    }

    @IsTest
    static void matchKeepsAcceptedAndAllowsApproval() {
        ApplicationForm f = formFor('Thandi', 'Demo', '9004129999085');
        Assert.isTrue(viaFlowAction(f.Id));
        Assert.areEqual('Accepted', result(f.Id));
    }

    @IsTest
    static void mismatchRejectsTheIdentityAndBlocksApproval() {
        ApplicationForm f = formFor('Lerato', 'Mokoena', '9201189998086');
        Assert.isFalse(viaFlowAction(f.Id));
        Assert.areEqual('Rejected', result(f.Id));
    }

    @IsTest
    static void aFixedMismatchIsAcceptedAgain() {
        ApplicationForm f = formFor('Lerato', 'Mokoena', '9201189998086');
        Assert.isFalse(CoinitIdentityGate.apply(f.Id));
        Lead l = [SELECT Id FROM Lead WHERE Id IN (SELECT LeadId FROM ApplicationForm WHERE Id = :f.Id)];
        l.ID_Number__c = '9004129999085';
        l.FirstName = 'Thandi';
        l.LastName = 'Demo';
        update l;
        Assert.isTrue(CoinitIdentityGate.apply(f.Id));
        Assert.areEqual('Accepted', result(f.Id));
    }

    @IsTest
    static void noIdNumberBlocksApproval() {
        ApplicationForm f = formFor('Thandi', 'Demo', null);
        Assert.isFalse(CoinitIdentityGate.apply(f.Id));
        Assert.areEqual('Rejected', result(f.Id));
    }

    @IsTest
    static void aWrongCheckDigitAllowsApproval() {
        ApplicationForm f = formFor('Thandi', 'Demo', '9004129999086');
        Assert.isTrue(viaFlowAction(f.Id));
        Assert.areEqual('Accepted', result(f.Id));
    }

    @IsTest
    static void anImpossibleDateAllowsApproval() {
        ApplicationForm f = formFor('Thandi', 'Demo', '9013129999086'); // month 13
        Assert.isTrue(viaFlowAction(f.Id));
        Assert.areEqual('Accepted', result(f.Id));
    }

    @IsTest
    static void aShortNumberAllowsApproval() {
        ApplicationForm f = formFor('Thandi', 'Demo', '123');
        Assert.isTrue(viaFlowAction(f.Id));
        Assert.areEqual('Accepted', result(f.Id));
    }

    @IsTest
    static void demoSequencesBlockApprovalAlsoWithAnImpossibleDate() {
        ApplicationForm f = formFor('Lerato', 'Mokoena', '9213189998086'); // different surname, month 13
        Assert.isFalse(viaFlowAction(f.Id));
        Assert.areEqual('Rejected', result(f.Id));
        update new Lead(Id = [SELECT LeadId FROM ApplicationForm WHERE Id = :f.Id].LeadId, ID_Number__c = '7813029997080'); // deceased, month 13
        Assert.isFalse(viaFlowAction(f.Id));
        Assert.areEqual('Rejected', result(f.Id));
    }

    @IsTest
    static void formWithoutALeadIsNotChanged() {
        Account a = new Account(Name = 'Demo Customer (test)');
        insert a;
        ApplicationForm f = new ApplicationForm(AccountId = a.Id, UsageType = 'DepositOrigination', Stage = 'Submitted');
        insert f;
        Assert.isTrue(CoinitIdentityGate.apply(f.Id));
    }

    @IsTest
    static void failsClosedWhenTheCheckCannotRun() {
        Assert.isFalse(CoinitIdentityGate.apply(null));
    }

    @IsTest
    static void aLeadOnlyFormHasNoAccount() {
        ApplicationForm f = formFor('Thandi', 'Demo', '9004129999085');
        Assert.areEqual(null, [SELECT AccountId FROM ApplicationForm WHERE Id = :f.Id].AccountId);
    }
}

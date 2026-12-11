/** PRD 5 R6: the agent flow CoinIT_Application_Status answers for a site applicant (email and date of birth from the ID number). Made-up data only. */
@IsTest
private class CoinitApplicationStatus_Test {
    private static final String ID_OK = '9004129999085';

    private static Map<String, Object> ask(String email, Date dob) {
        Flow.Interview i = Flow.Interview.createInterview('CoinIT_Application_Status', new Map<String, Object>{ 'email' => email, 'dateOfBirth' => dob });
        i.start();
        return new Map<String, Object>{ 'verified' => i.getVariableValue('verified'), 'message' => i.getVariableValue('statusMessage') };
    }

    /** A site applicant who submitted: the R1 flow makes the form and the profile, with the date of birth from the ID number. */
    private static Lead submit(String email) {
        Lead l = new Lead(FirstName = 'Zzdemo', LastName = 'Madeup', Company = 'Zzdemo Madeup', Email = email, MobilePhone = '0825550101',
            ID_Number__c = ID_OK, Application_Status__c = 'In progress', Application_Account_Type__c = 'Everyday');
        insert l;
        l.Application_Status__c = 'Submitted';
        update l;
        return l;
    }

    @IsTest
    static void siteApplicantWithNoAccountGetsTheStatus() {
        Lead l = submit('zzdemo.status1@example.com');
        PartyProfile p = [SELECT DateOfBirth, AccountId FROM PartyProfile WHERE LeadId = :l.Id];
        Assert.areEqual(Date.newInstance(1990, 4, 12), p.DateOfBirth, 'date of birth comes from the ID number');
        Assert.isNull(p.AccountId);
        Map<String, Object> r = ask('zzdemo.status1@example.com', Date.newInstance(1990, 4, 12));
        Assert.areEqual(true, r.get('verified'));
        Assert.isTrue(((String) r.get('message')).contains('our team is checking it'), (String) r.get('message'));
        Assert.isFalse(((String) r.get('message')).contains(ID_OK), 'no ID number in the answer');
    }

    @IsTest
    static void referredApplicantIsToldItIsOnHold() {
        Lead l = submit('zzdemo.status2@example.com');
        ApplicationForm f = [SELECT Id FROM ApplicationForm WHERE LeadId = :l.Id];
        Assert.areEqual('Referred', CoinitDecision.run(f.Id, 'Refer', 'Need a clearer photo (test)').outcome);
        Map<String, Object> r = ask('zzdemo.status2@example.com', Date.newInstance(1990, 4, 12));
        Assert.isTrue(((String) r.get('message')).contains('on hold'), (String) r.get('message'));
    }

    @IsTest
    static void approvedApplicantIsToldTheAccountIsOpen() {
        Lead l = submit('zzdemo.status3@example.com');
        ApplicationForm f = [SELECT Id FROM ApplicationForm WHERE LeadId = :l.Id];
        CoinitDecision.Response d = CoinitDecision.run(f.Id, 'Approve', 'Documents match (test)');
        Assert.areEqual('Approved', d.outcome, d.message);
        Map<String, Object> r = ask('zzdemo.status3@example.com', Date.newInstance(1990, 4, 12));
        Assert.isTrue(((String) r.get('message')).contains('is approved'), (String) r.get('message'));
    }

    @IsTest
    static void wrongDateOfBirthShareNothing() {
        submit('zzdemo.status4@example.com');
        Map<String, Object> r = ask('zzdemo.status4@example.com', Date.newInstance(1990, 4, 13));
        Assert.areEqual(false, r.get('verified'));
        Assert.isTrue(((String) r.get('message')).contains('cannot share any application information'));
    }

    @IsTest
    static void existingCustomerWithAnAccountStillWorks() {
        Account a = new Account(FirstName = 'Thandi', LastName = 'Mokoena', PersonEmail = 'thandi.m@example.com',
            RecordTypeId = [SELECT Id FROM RecordType WHERE SobjectType = 'Account' AND IsPersonType = true LIMIT 1].Id);
        insert a;
        insert new PartyProfile(Name = 'Thandi Mokoena', FullName = 'Thandi Mokoena', AccountId = a.Id, Type = 'Individual',
            PrimaryEmail = 'thandi.m@example.com', DateOfBirth = Date.newInstance(1992, 3, 14));
        insert new ApplicationForm(AccountId = a.Id, UsageType = 'DepositOrigination', Stage = 'Submitted', SubmissionDate = Date.today());
        Map<String, Object> r = ask('thandi.m@example.com', Date.newInstance(1992, 3, 14));
        Assert.areEqual(true, r.get('verified'));
        Assert.isTrue(((String) r.get('message')).contains('our team is checking it'), (String) r.get('message'));
    }

    @IsTest
    static void aVerifiedApplicantWithNoFormIsToldSo() {
        insert new PartyProfile(Name = 'Nobody Madeup', FullName = 'Nobody Madeup', Type = 'Individual',
            PrimaryEmail = 'zzdemo.status6@example.com', DateOfBirth = Date.newInstance(1990, 4, 12));
        Map<String, Object> r = ask('zzdemo.status6@example.com', Date.newInstance(1990, 4, 12));
        Assert.isTrue(((String) r.get('message')).contains('found no account application'), (String) r.get('message'));
    }
}

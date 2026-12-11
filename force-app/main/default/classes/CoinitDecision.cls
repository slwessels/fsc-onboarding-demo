/** Called by the KYC review flow. Approves or refers an application form. Demo data only. */
public with sharing class CoinitDecision {
    public class Request {
        @InvocableVariable(label='Application Form Id' required=true)
        public Id applicationFormId;
        @InvocableVariable(label='Decision (Approve or Refer)' required=true)
        public String decision;
        @InvocableVariable(label='Note or reason')
        public String reason;
    }

    public class Response {
        /** Approved, Referred, NotAllowed, ExistingAccount, Closed or Error. */
        @InvocableVariable(label='Outcome')
        public String outcome;
        @InvocableVariable(label='Message')
        public String message;
        @InvocableVariable(label='Account number')
        public String accountNumber;
    }

    private static final Set<String> OPEN_STAGES = new Set<String>{ 'Submitted', 'In Review', 'On Hold' };
    @TestVisible private static Boolean failBeforeCommit = false;

    private class StopException extends Exception {
        public Response response;
    }

    @InvocableMethod(label='Approve or refer an application' description='Approve opens a person account and a bank account. Refer puts the application on hold.')
    public static List<Response> decide(List<Request> requests) {
        List<Response> out = new List<Response>();
        for (Request r : requests) {
            out.add(run(r.applicationFormId, r.decision, r.reason));
        }
        return out;
    }

    public static Response run(Id formId, String decision, String reason) {
        Savepoint sp = Database.setSavepoint();
        try {
            ApplicationForm form = [SELECT Id, Name, Stage, LeadId, AccountId FROM ApplicationForm WHERE Id = :formId WITH USER_MODE LIMIT 1];
            if (!OPEN_STAGES.contains(form.Stage)) {
                return reply('Closed', 'This application is already decided. Stage: ' + form.Stage, null);
            }
            if (decision == 'Refer') {
                return refer(form, reason);
            }
            if (decision == 'Approve') {
                return approve(form, reason);
            }
            return reply('Error', 'Unknown decision.', null);
        } catch (StopException s) {
            Database.rollback(sp);
            return s.response;
        } catch (Exception e) {
            Database.rollback(sp);
            // Never put record values in the message: only the error type and text of the platform.
            System.debug(LoggingLevel.ERROR, 'CoinitDecision failed: ' + e.getTypeName());
            return reply('Error', 'Nothing was saved. ' + e.getMessage(), null);
        }
    }

    private static Response reply(String outcome, String message, String accountNumber) {
        Response r = new Response();
        r.outcome = outcome;
        r.message = message;
        r.accountNumber = accountNumber;
        return r;
    }

    private static Response stop(String outcome, String message) {
        StopException s = new StopException();
        s.response = reply(outcome, message, null);
        throw s;
    }

    private static String officer() {
        return UserInfo.getFirstName() + ' ' + UserInfo.getLastName();
    }

    private static ApplicationFormProduct lineOf(Id formId) {
        List<ApplicationFormProduct> lines = [SELECT Id, ProductId, InitialDepositAmount FROM ApplicationFormProduct WHERE ApplicationFormId = :formId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1];
        return lines.isEmpty() ? null : lines[0];
    }

    private static PartyProfile profileOf(ApplicationForm form) {
        List<PartyProfile> p;
        if (form.AccountId != null) {
            p = [SELECT Id, FirstName, LastName, FullName, DateOfBirth, PrimaryEmail, PrimaryPhone FROM PartyProfile WHERE AccountId = :form.AccountId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1];
        } else {
            p = [SELECT Id, FirstName, LastName, FullName, DateOfBirth, PrimaryEmail, PrimaryPhone FROM PartyProfile WHERE LeadId = :form.LeadId WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1];
        }
        return p.isEmpty() ? null : p[0];
    }

    private static void stampLead(Id leadId, String status, String reason) {
        if (leadId == null) {
            return;
        }
        // The status and the decision stamp are set by this rule, not typed by the officer, so officers need no edit right on them.
        Database.update(new Lead(Id = leadId, Application_Status__c = status, Decision_Date__c = Date.today(),
            Decision_By__c = officer(), Decision_Reason__c = reason), AccessLevel.SYSTEM_MODE);
    }

    private static Response refer(ApplicationForm form, String reason) {
        ApplicationFormProduct line = lineOf(form.Id);
        Database.update(new ApplicationForm(Id = form.Id, Stage = 'On Hold'), AccessLevel.USER_MODE);
        if (line != null) {
            Database.update(new ApplicationFormProduct(Id = line.Id, ApplicantVisibleStatus = 'Need More Info'), AccessLevel.USER_MODE);
        }
        stampLead(form.LeadId, 'Under review', reason);
        Database.insert(new Task(Subject = 'KYC decision: Referred', Status = 'Completed', ActivityDate = Date.today(), OwnerId = UserInfo.getUserId(),
            WhatId = form.Id, Description = 'Application ' + form.Name + ' referred by ' + officer() + ' on ' + System.now().format() + '. Reason: ' + reason), AccessLevel.USER_MODE);
        return reply('Referred', 'The application is on hold and the customer status is Need More Info.', null);
    }

    private static Response approve(ApplicationForm form, String reason) {
        ApplicationFormProduct line = lineOf(form.Id);
        PartyProfile profile = profileOf(form);
        if (profile == null) {
            return reply('NotAllowed', 'There is no party profile for this application.', null);
        }
        // Same rules as the page: identity follows the ID check verdict, screening Clear, risk not High.
        Boolean idCheck = CoinitIdentityGate.apply(form.Id);
        List<PartyIdentityVerification> ids = [SELECT Result FROM PartyIdentityVerification WHERE PartyProfileId = :profile.Id WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1];
        List<PartyScreeningSummary> scr = [SELECT ScreeningDecision FROM PartyScreeningSummary WHERE PartyProfileId = :profile.Id WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1];
        List<PartyProfileRisk> risk = [SELECT RiskCategory FROM PartyProfileRisk WHERE PartyProfileId = :profile.Id WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 1];
        Boolean allowed = idCheck && !ids.isEmpty() && ids[0].Result == 'Accepted'
            && !scr.isEmpty() && scr[0].ScreeningDecision == 'Clear'
            && !risk.isEmpty() && risk[0].RiskCategory != 'High';
        if (!allowed) {
            return reply('NotAllowed', 'Identity must be Accepted, screening must be Clear and risk must not be High.', null);
        }

        Lead lead;
        if (form.LeadId != null) {
            lead = [SELECT Id, FirstName, LastName, Email, MobilePhone, Home_Street__c, Home_Suburb__c, Home_City__c, Home_Province__c, Home_Postal_Code__c, Application_Account_Type__c
                    FROM Lead WHERE Id = :form.LeadId WITH USER_MODE LIMIT 1];
        }
        Id accountId = form.AccountId;
        String name = profile.FullName;
        if (accountId == null) {
            if (lead == null) {
                return reply('NotAllowed', 'The application has no account and no Lead.', null);
            }
            String email = String.isBlank(lead.Email) ? profile.PrimaryEmail : lead.Email;
            if (String.isNotBlank(email)) {
                List<Account> same = [SELECT Id, Name FROM Account WHERE IsPersonAccount = true AND PersonEmail = :email WITH USER_MODE LIMIT 1];
                if (!same.isEmpty()) {
                    return reply('ExistingAccount', 'A person account with this email already exists: ' + same[0].Name
                        + ' (' + same[0].Id + '). Nothing was created. Check whether this is the same person, then refer the application or resolve the clash first.', null);
                }
            }
            Account acc = new Account(
                RecordTypeId = [SELECT Id FROM RecordType WHERE SobjectType = 'Account' AND IsPersonType = true AND IsActive = true LIMIT 1].Id,
                FirstName = String.isBlank(profile.FirstName) ? lead.FirstName : profile.FirstName,
                LastName = String.isBlank(profile.LastName) ? lead.LastName : profile.LastName,
                PersonEmail = email,
                PersonMobilePhone = String.isBlank(lead.MobilePhone) ? profile.PrimaryPhone : lead.MobilePhone,
                PersonBirthdate = profile.DateOfBirth,
                PersonMailingStreet = String.isBlank(lead.Home_Suburb__c) ? lead.Home_Street__c : lead.Home_Street__c + ', ' + lead.Home_Suburb__c,
                PersonMailingCity = lead.Home_City__c,
                PersonMailingState = lead.Home_Province__c,
                PersonMailingPostalCode = lead.Home_Postal_Code__c,
                PersonMailingCountry = 'South Africa');
            Database.insert(acc, AccessLevel.USER_MODE);
            accountId = acc.Id;
            name = [SELECT Name FROM Account WHERE Id = :accountId WITH USER_MODE].Name;
        } else {
            name = [SELECT Name FROM Account WHERE Id = :accountId WITH USER_MODE].Name;
        }

        // Account type: the product line decides. Fall back to the type the customer chose on the site, then Savings.
        String productName = '';
        if (line != null && line.ProductId != null) {
            productName = [SELECT Name FROM Product2 WHERE Id = :line.ProductId WITH USER_MODE].Name;
        }
        Boolean everyday = productName.contains('Checking') || (productName == '' && lead != null && lead.Application_Account_Type__c == 'Everyday');
        String type = everyday ? 'Checking' : 'Savings';
        String label = everyday ? 'Everyday' : 'Savings';
        String number1 = (everyday ? 'EVD-' : 'SAV-') + form.Name;
        // No invented deposit: zero when the application has none.
        Decimal opening = (line == null || line.InitialDepositAmount == null) ? 0 : line.InitialDepositAmount;

        FinancialAccount fa = new FinancialAccount(Name = label + ' - ' + name, FinancialAccountNumber = number1, Type = type,
            Status = 'Active', OpeningDate = Date.today(), ProductId = line == null ? null : line.ProductId);
        Database.insert(fa, AccessLevel.USER_MODE);
        Database.insert(new FinancialAccountParty(AccountId = accountId, FinancialAccountId = fa.Id, Role = 'Owner'), AccessLevel.USER_MODE);
        Database.insert(new FinancialAccountBalance(FinancialAccountId = fa.Id, Type = 'Available Balance', Amount = opening, BalanceAsOfDate = System.now()), AccessLevel.USER_MODE);

        Database.update(new ApplicationForm(Id = form.Id, Stage = 'Approved', CompletionDate = Date.today(), AccountId = accountId), AccessLevel.USER_MODE);
        if (line != null) {
            Database.update(new ApplicationFormProduct(Id = line.Id, ApplicantVisibleStatus = 'Approved'), AccessLevel.USER_MODE);
        }
        Database.update(new PartyProfile(Id = profile.Id, ReviewDecision = 'Accepted', Stage = 'Approved', AccountId = accountId), AccessLevel.USER_MODE);
        stampLead(form.LeadId, 'Approved', reason);

        List<Task> tasks = new List<Task>{
            new Task(Subject = 'Offer an investment product to ' + name, Status = 'Not Started', Priority = 'High', ActivityDate = Date.today() + 2,
                OwnerId = UserInfo.getUserId(), WhatId = accountId,
                Description = 'KYC is approved and the ' + label + ' account is open. Discuss an investment product.'),
            new Task(Subject = 'KYC decision: Approved', Status = 'Completed', ActivityDate = Date.today(), OwnerId = UserInfo.getUserId(), WhatId = form.Id,
                Description = 'Application ' + form.Name + ' approved by ' + officer() + ' on ' + System.now().format() + '. Note: ' + reason)
        };
        Database.insert(tasks, AccessLevel.USER_MODE);
        if (failBeforeCommit) {
            throw new CalloutException('Test failure');
        }
        return reply('Approved', label + ' account ' + number1 + ' is open. The banker has a task to offer an investment product.', number1);
    }
}

/** Saves the two demo journeys. Runs in user mode so object and field permissions apply. */
public with sharing class CoinitBankController {
    private static final Set<String> ACCOUNTS = new Set<String>{ 'Everyday', 'Savings' };
    private static final Set<String> GOALS = new Set<String>{ 'Rainy day', 'Education', 'Retirement' };
    private static final Set<String> RISKS = new Set<String>{ 'Cautious', 'Balanced', 'Growth' };
    private static final Set<String> SOURCES = new Set<String>{ 'Salary', 'Business income', 'Savings', 'Investment returns',
            'Pension or retirement payout', 'Sale of property or assets', 'Inheritance', 'Gift', 'Other' };
    private static final Set<String> NO_TIN_REASONS = new Set<String>{ 'A', 'B', 'C' };
    private static final Set<String> US_NAMES = new Set<String>{ 'us', 'usa', 'united states', 'united states of america' };
    public static final String WHATSAPP_VERSION = 'wa-v1-2026-12';
    public static final String DECLARATION_VERSION = 'v1-2026-12';

    /** One country of tax residency: a tax number, or the CRS reason there is none. */
    public class TaxResidency {
        @AuraEnabled public String country;
        @AuraEnabled public String taxNumber;
        @AuraEnabled public String noTinReason;
        @AuraEnabled public String explanation;
    }

    /**
     * One-shot submit. The residency rows arrive as one JSON text. Not callable from the site any more:
     * the apply page saves screen by screen through CoinitApplicationController.
     */
    public static String submitApplicationJson(String firstName, String lastName, String email, String accountType,
            Boolean usPerson, String residenciesJson, Boolean declared,
            String idNumber, String mobile, Boolean isWhatsApp, Boolean whatsAppConsent) {
        List<TaxResidency> rows = parseResidencies(residenciesJson);
        ContactInfo info = new ContactInfo();
        info.idNumber = idNumber;
        info.mobile = mobile;
        info.isWhatsApp = isWhatsApp == true;
        info.whatsAppConsent = whatsAppConsent == true;
        return submitApplication(firstName, lastName, email, accountType, usPerson, rows, declared, info);
    }

    /** A visitor who is not a South African resident can leave their name and email. We only onboard South African residents for now. */
    @AuraEnabled
    public static void joinWaitingList(String name, String email) {
        String full = String.isBlank(name) ? '' : name.trim();
        if (full.length() < 2 || String.isBlank(email) || !email.contains('@')) {
            throw fail('Please enter your name and email.');
        }
        Integer space = full.indexOf(' ');
        Lead waiting = new Lead(
            FirstName = space > 0 ? full.substring(0, space).left(40) : null,
            LastName = (space > 0 ? full.substring(space + 1) : full).left(80),
            Email = email.trim(),
            Company = full.left(255),
            Description = 'CoinIT waiting list: not a South African resident. Not onboarded for now.'
        );
        insert as user waiting;
    }

    /** ID number, mobile and WhatsApp permission, as given on the apply page. */
    public class ContactInfo {
        public String idNumber;
        public String mobile;
        public Boolean isWhatsApp = false;
        public Boolean whatsAppConsent = false;
    }

    /** Older entry point without contact details. Used by tests. */
    public static String submitApplication(String firstName, String lastName, String email, String accountType,
            Boolean usPerson, List<TaxResidency> residencies, Boolean declared) {
        return submitApplication(firstName, lastName, email, accountType, usPerson, residencies, declared, null);
    }

    /** Saves the application as a Lead and returns its application reference. */
    public static String submitApplication(String firstName, String lastName, String email, String accountType,
            Boolean usPerson, List<TaxResidency> residencies, Boolean declared, ContactInfo info) {
        if (String.isBlank(firstName) || String.isBlank(lastName) || String.isBlank(email) || !isAccountType(accountType)) {
            throw fail('Please complete every field.');
        }
        checkDeclaration(usPerson, residencies, declared);
        String idNumber;
        String mobile;
        if (info != null) {
            idNumber = checkIdNumber(info.idNumber);
            mobile = checkMobile(info.mobile);
        }
        TaxAnswer tax = checkResidencies(usPerson, residencies);
        Lead applicant = new Lead(
            FirstName = firstName.trim().left(40),
            LastName = lastName.trim().left(80),
            Email = email.trim(),
            Company = (firstName.trim() + ' ' + lastName.trim()).left(255),
            Description = 'CoinIT demo application: ' + accountType + ' account',
            US_Person__c = usPerson,
            Tax_Residencies__c = tax.lines,
            Tax_Review_Required__c = usPerson || tax.foreign,
            Tax_Declared_At__c = System.now(),
            Tax_Declaration_Version__c = DECLARATION_VERSION
        );
        if (info != null) {
            applicant.ID_Number__c = idNumber;
            applicant.MobilePhone = mobile;
            applicant.Is_WhatsApp__c = info.isWhatsApp == true;
            // Permission only counts when the number is on WhatsApp and the customer ticked the box.
            Boolean consent = info.isWhatsApp == true && info.whatsAppConsent == true;
            applicant.WhatsApp_Consent__c = consent;
            if (consent) {
                applicant.WhatsApp_Consent_At__c = System.now();
                applicant.WhatsApp_Consent_Version__c = WHATSAPP_VERSION;
            }
        }
        // The reference is made here, not read back: a guest cannot read the Lead it just created.
        for (Integer attempt = 1; attempt <= 3; attempt++) {
            applicant.Application_Ref__c = newReference();
            try {
                insert as user applicant;
                return applicant.Application_Ref__c;
            } catch (DmlException e) {
                if (attempt == 3 || !e.getMessage().contains('DUPLICATE_VALUE')) {
                    throw e;
                }
            }
        }
        return null;
    }

    // ----- checks shared with CoinitApplicationController -----

    public static Boolean isAccountType(String accountType) {
        return ACCOUNTS.contains(accountType);
    }

    /** The ID number without spaces, or an error. */
    public static String checkIdNumber(String raw) {
        String idNumber = String.isBlank(raw) ? '' : raw.replaceAll('\\s', '');
        // Only the length and digits are checked. The date and check digit are left to the Home Affairs check.
        if (!Pattern.matches('\\d{13}', idNumber)) {
            throw fail('Please check your ID number. It should be 13 digits. For this demo, use a made-up number.');
        }
        return idNumber;
    }

    /** The mobile number as +27..., or an error. */
    public static String checkMobile(String raw) {
        String mobile = normaliseMobile(raw);
        if (mobile == null) {
            throw fail('Please enter a South African mobile number, for example 082 555 0101.');
        }
        return mobile;
    }

    public static List<TaxResidency> parseResidencies(String residenciesJson) {
        try {
            return String.isBlank(residenciesJson) ? null : (List<TaxResidency>) JSON.deserialize(residenciesJson, List<TaxResidency>.class);
        } catch (Exception e) {
            throw fail('Please answer the tax residency questions.');
        }
    }

    public static void checkDeclaration(Boolean usPerson, List<TaxResidency> residencies, Boolean declared) {
        if (usPerson == null || residencies == null || residencies.isEmpty() || residencies.size() > 5) {
            throw fail('Please answer the tax residency questions.');
        }
        if (declared != true) {
            throw fail('Please confirm your tax declaration.');
        }
    }

    /** The checked residency rows, ready to store. */
    public class TaxAnswer {
        public String lines;
        public Boolean foreign = false;
    }

    /** A country as it is stored: trimmed, with every spelling of the US made the same. */
    public static String countryName(String raw) {
        String country = raw.trim();
        return US_NAMES.contains(country.toLowerCase().remove('.')) ? 'United States' : country.left(60);
    }

    public static TaxAnswer checkResidencies(Boolean usPerson, List<TaxResidency> residencies) {
        TaxAnswer answer = new TaxAnswer();
        List<String> lines = new List<String>();
        Set<String> countries = new Set<String>();
        for (TaxResidency residency : residencies) {
            String country = residency.country?.trim();
            if (String.isBlank(country)) {
                throw fail('Please name each country of tax residency.');
            }
            country = countryName(country);
            Boolean isUs = country == 'United States';
            if (!countries.add(country.toLowerCase())) {
                throw fail('Please list each country once.');
            }
            String taxNumber = residency.taxNumber?.trim();
            if (isUs && (usPerson != true || String.isBlank(taxNumber))) {
                throw fail('For the United States, answer Yes to the US question and give your US taxpayer number.');
            }
            if (String.isBlank(taxNumber)) {
                if (!NO_TIN_REASONS.contains(residency.noTinReason)) {
                    throw fail('Give a tax number for each country, or a reason why you have none.');
                }
                if (residency.noTinReason == 'B' && String.isBlank(residency.explanation)) {
                    throw fail('Please explain why you cannot get a tax number.');
                }
                String why = String.isBlank(residency.explanation) ? '' : ' ' + residency.explanation.trim().left(200);
                lines.add(country.left(60) + ' | No tax number, reason ' + residency.noTinReason + why);
            } else {
                lines.add(country.left(60) + ' | Tax number: ' + taxNumber.left(40));
            }
            answer.foreign = answer.foreign || !country.equalsIgnoreCase('South Africa');
        }
        if (usPerson && !countries.contains('united states')) {
            throw fail('Please give your US taxpayer number.');
        }
        answer.lines = String.join(lines, '\n');
        return answer;
    }

    /** 082 555 0101 or +27 82 555 0101 becomes +27825550101. Returns null if it is not a South African number. */
    @TestVisible
    private static String normaliseMobile(String raw) {
        String digits = String.isBlank(raw) ? '' : raw.replaceAll('[^0-9]', '');
        if (digits.startsWith('27') && digits.length() == 11) {
            digits = digits.substring(2);
        } else if (digits.startsWith('0') && digits.length() == 10) {
            digits = digits.substring(1);
        }
        return Pattern.matches('[6-8]\\d{8}', digits) ? '+27' + digits : null;
    }

    /** CI-2026-123456: year plus six random digits. The field is unique, so a clash is retried. */
    public static String newReference() {
        Integer digits = Math.mod(Math.abs(Crypto.getRandomInteger()), 900000) + 100000;
        return 'CI-' + String.valueOf(Date.today().year()) + '-' + String.valueOf(digits);
    }

    @AuraEnabled
    public static void submitInvestment(Decimal monthlyAmount, String goal, String risk, String sourceOfFunds,
            String sourceDetail, Boolean sarsConsent, Boolean pepSelf, Boolean pepAssociate, String pepDetails) {
        if (UserInfo.getUserType() == 'Guest') {
            throw fail('Please sign in to invest.');
        }
        if (monthlyAmount == null || monthlyAmount < 50 || monthlyAmount > 100000 || !GOALS.contains(goal) || !RISKS.contains(risk)) {
            throw fail('Choose an amount from R50 to R100 000, a goal and a risk level.');
        }
        if (!SOURCES.contains(sourceOfFunds) || (sourceOfFunds == 'Other' && String.isBlank(sourceDetail))) {
            throw fail('Choose your source of funds, and describe it if you choose Other.');
        }
        if (sarsConsent == null) {
            throw fail('Please say whether we may retrieve your tax number from SARS.');
        }
        if (pepSelf == null || pepAssociate == null) {
            throw fail('Please answer both public official questions.');
        }
        Boolean pep = pepSelf || pepAssociate;
        if (pep && String.isBlank(pepDetails)) {
            throw fail('Please give the name, role and relationship of the public official.');
        }
        Case request = new Case(
            Source_of_Funds__c = sourceOfFunds,
            Source_of_Funds_Detail__c = sourceOfFunds == 'Other' ? sourceDetail.trim().left(200) : null,
            SARS_Consent__c = sarsConsent,
            SARS_Consent_Answered_At__c = System.now(),
            PEP_Self__c = pepSelf,
            PEP_Associate__c = pepAssociate,
            PEP_Details__c = pep ? pepDetails.trim().left(255) : null,
            Enhanced_Review_Required__c = pep || sourceOfFunds == 'Other',
            Subject = 'CoinIT demo investment request: ' + goal,
            Description = 'Monthly amount (ZAR): ' + monthlyAmount + '\nRisk level: ' + risk,
            Origin = 'Web'
        );
        insert as user request;
    }

    private static AuraHandledException fail(String message) {
        AuraHandledException error = new AuraHandledException(message);
        error.setMessage(message);
        return error;
    }
}

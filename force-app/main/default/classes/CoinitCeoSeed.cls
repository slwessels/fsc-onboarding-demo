/**
 * Builds the made-up data behind the CEO Monday dashboard (PRD 6). Everything is simulated: no real people, no real
 * ID numbers, no real marketing platform. Run it with scripts/9-seed-ceo-report.apex. Running it again deletes and
 * rebuilds ONLY the seed rows: Leads with Is_Seed__c true and an email starting zzseed. (and their Application Forms),
 * plus all rows of the two simulated objects. Other Leads are never touched. No random numbers are used, so every
 * run gives the same figures.
 */
public without sharing class CoinitCeoSeed {
    public static final String EMAIL_PREFIX = 'zzseed.';
    public static final Integer WEEKS = 10;

    private static final List<String> CHANNELS = new List<String>{ 'Email', 'SMS', 'App', 'Web', 'Influencer', 'Agent network' };
    // 24 slots per cycle: Email 5, SMS 3, App 6, Web 5, Influencer 3, Agent network 2.
    private static final List<String> CHANNEL_CYCLE = new List<String>{
        'Email', 'SMS', 'App', 'Web', 'Influencer', 'Agent network', 'App', 'Email', 'Web', 'App', 'SMS', 'Email',
        'App', 'Web', 'Influencer', 'Email', 'App', 'Web', 'SMS', 'Agent network', 'Web', 'Influencer', 'Email', 'App' };
    // 20 slots: 5 In progress, 4 Under review, 11 Approved. Picked with a step of 7 so the kinds are mixed.
    private static final List<String> STATUS_CYCLE = new List<String>{
        'In progress', 'In progress', 'In progress', 'In progress', 'In progress',
        'Under review', 'Under review', 'Under review', 'Under review',
        'Approved', 'Approved', 'Approved', 'Approved', 'Approved', 'Approved', 'Approved', 'Approved', 'Approved', 'Approved', 'Approved' };
    // Typical days from start to approval per week (oldest first): falling, about 7.5 on average. Added to a spread that sums to zero.
    private static final List<Integer> BASE_DAYS = new List<Integer>{ 10, 9, 9, 9, 8, 8, 7, 7, 7, 6 };
    private static final List<Integer> SPREAD = new List<Integer>{ -3, -1, 0, 1, 3 };
    private static final Map<String, Decimal> COST_PER_START = new Map<String, Decimal>{
        'Email' => 90, 'SMS' => 110, 'App' => 70, 'Web' => 140, 'Influencer' => 420, 'Agent network' => 85 };
    private static final Map<String, Integer> CLICKS_PER_START = new Map<String, Integer>{
        'Email' => 22, 'SMS' => 15, 'App' => 12, 'Web' => 30, 'Influencer' => 45, 'Agent network' => 6 };
    // Customers, investment holders per channel: 100,000 and 14,000 in total (14.0 percent).
    private static final Map<String, List<Integer>> BASE = new Map<String, List<Integer>>{
        'Email' => new List<Integer>{ 24000, 3600 }, 'SMS' => new List<Integer>{ 12000, 1400 }, 'App' => new List<Integer>{ 30000, 4900 },
        'Web' => new List<Integer>{ 20000, 2100 }, 'Influencer' => new List<Integer>{ 6000, 500 }, 'Agent network' => new List<Integer>{ 8000, 1500 } };
    private static final List<String> FIRST = new List<String>{ 'Thandi', 'Sipho', 'Lerato', 'Pieter', 'Ayesha', 'Naledi', 'Johan', 'Zanele', 'Kabelo', 'Anika' };

    public class Summary {
        public Integer leads = 0;
        public Integer forms = 0;
        public Integer campaignRows = 0;
        public Integer customerRows = 0;
    }

    public static Summary run() {
        clear();
        Summary result = new Summary();
        Date today = Date.today();
        List<Lead> leads = new List<Lead>();
        Map<String, Integer> startedByWeekChannel = new Map<String, Integer>();
        Integer k = 0;
        for (Integer w = 0; w < WEEKS; w++) {
            Date weekStart = today.addDays(-7 * (WEEKS - w));
            Integer count = 22 + (w * 5) / 9;
            Integer approvedInWeek = 0;
            for (Integer i = 0; i < count; i++) {
                String channel = CHANNEL_CYCLE[Math.mod(k, 24)];
                String status = STATUS_CYCLE[Math.mod(k * 7, 20)];
                Integer dayOffset = Math.mod(k, 5);
                Date started = weekStart.addDays(dayOffset);
                Lead l = new Lead(
                    FirstName = FIRST[Math.mod(k, FIRST.size())], LastName = 'Seed' + (k + 1),
                    Email = EMAIL_PREFIX + String.valueOf(k + 1).leftPad(3, '0') + '@example.com',
                    Application_Status__c = status, Application_Step__c = status == 'In progress' ? 1 + Math.mod(k, 4) : 5,
                    Application_Account_Type__c = Math.mod(k, 3) == 0 ? 'Savings' : 'Everyday',
                    Source_Channel__c = channel, Is_Seed__c = true, Started_On__c = started,
                    WhatsApp_Consent__c = Math.mod(k, 25) < 17, Is_WhatsApp__c = Math.mod(k, 25) < 17);
                l.Company = l.FirstName + ' ' + l.LastName;
                if (l.WhatsApp_Consent__c) {
                    l.WhatsApp_Consent_At__c = Datetime.newInstance(started, Time.newInstance(9 + Math.mod(k, 8), 15, 0, 0));
                    l.WhatsApp_Consent_Version__c = CoinitBankController.WHATSAPP_VERSION;
                }
                if (status == 'Approved') {
                    Integer days = Math.max(1, BASE_DAYS[w] + SPREAD[Math.mod(approvedInWeek, 5)]);
                    approvedInWeek++;
                    if (w == WEEKS - 1) {
                        // The newest week cannot be decided in the future.
                        days = Math.min(days, 7 - dayOffset);
                    }
                    l.Decision_Date__c = started.addDays(days);
                    l.Decision_Reason__c = 'Simulated demo decision';
                }
                leads.add(l);
                String key = w + '|' + channel;
                startedByWeekChannel.put(key, (startedByWeekChannel.get(key) == null ? 0 : startedByWeekChannel.get(key)) + 1);
                k++;
            }
        }
        insert leads;
        result.leads = leads.size();

        List<ApplicationForm> forms = new List<ApplicationForm>();
        for (Lead l : leads) {
            if (l.Application_Status__c != 'In progress') {
                forms.add(new ApplicationForm(LeadId = l.Id, UsageType = 'DepositOrigination', Title = 'Simulated demo application ' + l.LastName,
                    Stage = l.Application_Status__c == 'Approved' ? 'Approved' : 'Submitted', SubmissionDate = l.Started_On__c.addDays(1),
                    CompletionDate = l.Decision_Date__c));
            }
        }
        insert forms;
        result.forms = forms.size();

        List<Campaign_Result__c> campaign = new List<Campaign_Result__c>();
        for (Integer w = 0; w < WEEKS; w++) {
            for (String channel : CHANNELS) {
                Integer started = startedByWeekChannel.get(w + '|' + channel);
                started = started == null ? 0 : started;
                Integer clicks = started * CLICKS_PER_START.get(channel);
                campaign.add(new Campaign_Result__c(Channel__c = channel, Week_Start__c = today.addDays(-7 * (WEEKS - w)), Signups_Started__c = started,
                    Clicks__c = clicks, Impressions__c = clicks * 24,
                    Spend_ZAR__c = started * COST_PER_START.get(channel) * (100 + Math.mod(w, 3) * 2) / 100));
            }
        }
        insert campaign;
        result.campaignRows = campaign.size();

        List<Seed_Customer_Base__c> customers = new List<Seed_Customer_Base__c>();
        for (String channel : CHANNELS) {
            customers.add(new Seed_Customer_Base__c(Channel__c = channel, Customers__c = BASE.get(channel)[0], Investment_Customers__c = BASE.get(channel)[1]));
        }
        insert customers;
        result.customerRows = customers.size();
        return result;
    }

    /** Deletes only seed rows: seed Leads (flag and email prefix) with their forms, and the two simulated objects. */
    public static void clear() {
        delete [SELECT Id FROM ApplicationForm WHERE Lead.Is_Seed__c = true AND Lead.Email LIKE 'zzseed.%'];
        delete [SELECT Id FROM Lead WHERE Is_Seed__c = true AND Email LIKE 'zzseed.%' AND IsConverted = false];
        delete [SELECT Id FROM Campaign_Result__c];
        delete [SELECT Id FROM Seed_Customer_Base__c];
    }
}

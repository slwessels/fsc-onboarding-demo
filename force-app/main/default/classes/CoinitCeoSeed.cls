/**
 * Builds the made-up data behind the CEO Monday dashboard (PRD 6 and PRD 7). Everything is simulated: no real people,
 * no real ID numbers, no real marketing platform. Run it with scripts/9-seed-ceo-report.apex; remove it with
 * scripts/10-remove-ceo-seed.apex. Running it again deletes and rebuilds ONLY the seed rows: Leads with Is_Seed__c true
 * and an email starting zzseed. (and their Application Forms), plus all rows of the three simulated objects.
 * Other Leads are never touched. No random numbers are used, so every run gives the same figures.
 *
 * The story (12 weeks, plus one earlier week of leads so the first week has decisions to count):
 *  - a seasonal bump in weeks 5 to 7, modest growth, about 14 accounts approved a week against a target of 15;
 *  - App is the star channel (high approval, low cost); Influencer is the weak one (low approval, high cost);
 *  - week 8 is the bad week: a simulated Home Affairs ID check outage. ID mismatch referrals jump and approvals slow;
 *  - "last 7 days" everywhere means the 7 days ending yesterday (day -7 to day -1), the same rows for the headline, the gauge and the last weekly bar;
 *  - KYC pass about 94 percent, manual review about 10 percent (the bad week is the dip);
 *  - days to approve fall from about 9 to about 6; investment-ready stays at 14,000 of 100,000.
 */
public without sharing class CoinitCeoSeed {
    public static final String EMAIL_PREFIX = 'zzseed.';
    public static final Integer WEEKS = 12;
    public static final Integer BAD_WEEK = 8;

    private static final List<String> CHANNELS = new List<String>{ 'Email', 'SMS', 'App', 'Web', 'Influencer', 'Agent network' };
    // 24 slots per cycle: Email 5, SMS 3, App 6, Web 5, Influencer 3, Agent network 2.
    private static final List<String> CHANNEL_CYCLE = new List<String>{
        'Email', 'SMS', 'App', 'Web', 'Influencer', 'Agent network', 'App', 'Email', 'Web', 'App', 'SMS', 'Email',
        'App', 'Web', 'Influencer', 'Email', 'App', 'Web', 'SMS', 'Agent network', 'Web', 'Influencer', 'Email', 'App' };
    // 20 outcomes per channel: A approved, P gave up (In progress), R referred (Under review), D declined. (No Submitted status: the Create Application Form flow adds its own form to a Submitted Lead.)
    // Few declines and referrals: about 94 percent of decided applications pass KYC and about 10 percent of submitted ones wait for a person (the bad week adds more referrals).
    private static final Map<String, String> OUTCOMES = new Map<String, String>{
        'App' => 'AAAAAAAAAAAAAAAPPPRD', 'Agent network' => 'AAAAAAAAAAAAAPPPPPRP', 'Email' => 'AAAAAAAAAAAPPPPPPPPD',
        'SMS' => 'AAAAAAAAAAAPPPPPPPRP', 'Web' => 'AAAAAAAAAAAPPPPPPPRD', 'Influencer' => 'AAAAAPPPPPPPPPPPRPRD' };
    private static final Map<String, Integer> MOBILE_SHARE = new Map<String, Integer>{
        'Email' => 60, 'SMS' => 90, 'App' => 95, 'Web' => 40, 'Influencer' => 75, 'Agent network' => 20 };
    // Leads per week. Index 0 is the earlier week, 1 to 12 are the twelve weeks (bump in 6 to 8).
    private static final List<Integer> COUNTS = new List<Integer>{ 20, 20, 21, 22, 24, 26, 28, 28, 26, 24, 25, 26, 27 };
    // Typical days from start to approval per week (earlier week first): falling.
    private static final List<Integer> BASE_DAYS = new List<Integer>{ 9, 9, 9, 8, 8, 8, 8, 7, 7, 7, 6, 6, 6 };
    private static final List<Integer> SPREAD = new List<Integer>{ -3, -1, 0, 1, 3 };
    private static final List<Integer> MOBILE_STEPS = new List<Integer>{ 2, 2, 2, 3, 3, 4 };
    private static final List<Integer> DESKTOP_STEPS = new List<Integer>{ 3, 4, 4, 4, 2, 3 };
    private static final Map<String, Decimal> COST_PER_START = new Map<String, Decimal>{
        'Email' => 90, 'SMS' => 110, 'App' => 70, 'Web' => 140, 'Influencer' => 420, 'Agent network' => 85 };
    private static final Map<String, Integer> CLICKS_PER_START = new Map<String, Integer>{
        'Email' => 22, 'SMS' => 15, 'App' => 12, 'Web' => 30, 'Influencer' => 45, 'Agent network' => 6 };
    // Customers, investment holders per channel: 100,000 and 14,000 in total (14.0 percent).
    private static final Map<String, List<Integer>> BASE = new Map<String, List<Integer>>{
        'Email' => new List<Integer>{ 24000, 3600 }, 'SMS' => new List<Integer>{ 12000, 1400 }, 'App' => new List<Integer>{ 30000, 4900 },
        'Web' => new List<Integer>{ 20000, 2100 }, 'Influencer' => new List<Integer>{ 6000, 500 }, 'Agent network' => new List<Integer>{ 8000, 1500 } };
    // Share activated in the first month (percent), and average early balance in rand, per channel.
    private static final Map<String, List<Integer>> ACTIVITY = new Map<String, List<Integer>>{
        'Email' => new List<Integer>{ 51, 1900 }, 'SMS' => new List<Integer>{ 44, 1100 }, 'App' => new List<Integer>{ 62, 2400 },
        'Web' => new List<Integer>{ 48, 1600 }, 'Influencer' => new List<Integer>{ 31, 800 }, 'Agent network' => new List<Integer>{ 55, 2100 } };
    private static final List<String> FIRST = new List<String>{ 'Thandi', 'Sipho', 'Lerato', 'Pieter', 'Ayesha', 'Naledi', 'Johan', 'Zanele', 'Kabelo', 'Anika' };

    public class Summary {
        public Integer leads = 0;
        public Integer forms = 0;
        public Integer campaignRows = 0;
        public Integer customerRows = 0;
        public Integer kpiRows = 0;
    }

    private static Decimal spendFor(String channel, Integer started, Integer w) {
        return started * COST_PER_START.get(channel) * (100 + Math.mod(Math.max(w, 0), 3) * 2) / 100;
    }

    private static String referralReason(Integer n, Integer w) {
        Integer j = Math.mod(n * 3 + w, 20);
        return j < 8 ? 'ID mismatch' : j < 15 ? 'Address mismatch' : j < 19 ? 'Duplicate email' : 'Other';
    }

    public static Summary run() {
        clear();
        Summary result = new Summary();
        Date today = Date.today();
        List<Lead> leads = new List<Lead>();
        Map<String, Integer> startedByWeekChannel = new Map<String, Integer>();
        Map<String, Integer> approvedByWeekChannel = new Map<String, Integer>();
        Map<String, Integer> perChannel = new Map<String, Integer>();
        Integer k = 0;
        Integer approvedCount = 0;
        for (Integer wi = 0; wi <= WEEKS; wi++) {
            Integer w = wi - 1;
            Date weekStart = today.addDays(-7 * (WEEKS - w));
            Integer approvedInWeek = 0;
            for (Integer i = 0; i < COUNTS[wi]; i++) {
                String channel = CHANNEL_CYCLE[Math.mod(k, 24)];
                Integer n = perChannel.get(channel) == null ? 0 : perChannel.get(channel);
                perChannel.put(channel, n + 1);
                String outcome = OUTCOMES.get(channel).substring(Math.mod(n * 7 + CHANNELS.indexOf(channel) * 3, 20), Math.mod(n * 7 + CHANNELS.indexOf(channel) * 3, 20) + 1);
                String reason = null;
                // The bad week: half of the approvals are held back by the simulated ID check outage.
                if (w == BAD_WEEK && outcome == 'A' && Math.mod(k, 2) == 0) {
                    outcome = 'R';
                    reason = 'ID mismatch';
                }
                String status = outcome == 'A' ? 'Approved' : outcome == 'P' ? 'In progress' : outcome == 'R' ? 'Under review' : 'Declined';
                if ((outcome == 'R' || outcome == 'D') && reason == null) {
                    reason = referralReason(n, w);
                }
                Boolean mobile = Math.mod(k * 37, 100) < MOBILE_SHARE.get(channel);
                Integer dayOffset = Math.mod(k, 5);
                Date started = weekStart.addDays(dayOffset);
                Integer step = 5;
                if (outcome == 'P') {
                    step = mobile ? MOBILE_STEPS[Math.mod(n, 6)] : DESKTOP_STEPS[Math.mod(n, 6)];
                }
                Boolean consent = status == 'Approved' ? Math.mod(approvedCount, 25) < 17 : Math.mod(k, 25) < 12;
                Lead l = new Lead(
                    FirstName = FIRST[Math.mod(k, FIRST.size())], LastName = 'Seed' + (k + 1),
                    Email = EMAIL_PREFIX + String.valueOf(k + 1).leftPad(3, '0') + '@example.com',
                    Application_Ref__c = 'CI-SIM-' + String.valueOf(k + 1).leftPad(3, '0'),
                    Application_Status__c = status, Application_Step__c = step,
                    Application_Account_Type__c = Math.mod(k, 3) == 0 ? 'Savings' : 'Everyday',
                    Source_Channel__c = channel, Is_Seed__c = true, Started_On__c = started,
                    Device_Type__c = mobile ? 'Mobile' : 'Desktop', Referral_Reason__c = reason,
                    Possible_Duplicate__c = reason == 'Duplicate email',
                    WhatsApp_Consent__c = consent, Is_WhatsApp__c = consent);
                l.Company = l.FirstName + ' ' + l.LastName;
                if (consent) {
                    l.WhatsApp_Consent_At__c = Datetime.newInstance(started, Time.newInstance(9 + Math.mod(k, 8), 15, 0, 0));
                    l.WhatsApp_Consent_Version__c = CoinitBankController.WHATSAPP_VERSION;
                }
                if (status == 'Approved') {
                    Integer days = Math.max(1, BASE_DAYS[wi] + SPREAD[Math.mod(approvedInWeek, 5)]);
                    approvedInWeek++;
                    approvedCount++;
                    if (w == BAD_WEEK) {
                        days += 5;
                    }
                    if (w == WEEKS - 1) {
                        // The newest week cannot be decided today or in the future: the "last 7 days" window ends yesterday.
                        days = Math.min(days, 6 - dayOffset);
                    }
                    l.Decision_Date__c = started.addDays(days);
                    l.Decision_Reason__c = 'Simulated demo decision';
                } else if (status == 'Declined') {
                    l.Decision_Date__c = started.addDays(Math.min(2, 6 - dayOffset));
                    l.Decision_Reason__c = 'Simulated demo decline';
                }
                leads.add(l);
                String key = w + '|' + channel;
                startedByWeekChannel.put(key, (startedByWeekChannel.get(key) == null ? 0 : startedByWeekChannel.get(key)) + 1);
                if (status == 'Approved') {
                    approvedByWeekChannel.put(key, (approvedByWeekChannel.get(key) == null ? 0 : approvedByWeekChannel.get(key)) + 1);
                }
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
                    CompletionDate = l.Application_Status__c == 'Approved' ? l.Decision_Date__c : null));
            }
        }
        insert forms;
        result.forms = forms.size();

        List<Campaign_Result__c> campaign = new List<Campaign_Result__c>();
        for (Integer w = 0; w < WEEKS; w++) {
            for (String channel : CHANNELS) {
                Integer started = startedByWeekChannel.get(w + '|' + channel);
                started = started == null ? 0 : started;
                Integer approved = approvedByWeekChannel.get(w + '|' + channel);
                Integer clicks = started * CLICKS_PER_START.get(channel);
                campaign.add(new Campaign_Result__c(Channel__c = channel, Week_Start__c = today.addDays(-7 * (WEEKS - w)), Signups_Started__c = started,
                    Approved__c = approved == null ? 0 : approved,
                    Clicks__c = clicks, Impressions__c = clicks * 24, Spend_ZAR__c = spendFor(channel, started, w)));
            }
        }
        insert campaign;
        result.campaignRows = campaign.size();

        List<Seed_Customer_Base__c> customers = new List<Seed_Customer_Base__c>();
        for (String channel : CHANNELS) {
            customers.add(new Seed_Customer_Base__c(Channel__c = channel, Customers__c = BASE.get(channel)[0], Investment_Customers__c = BASE.get(channel)[1],
                Activated_First_Month__c = BASE.get(channel)[0] * ACTIVITY.get(channel)[0] / 100, Avg_Early_Balance_ZAR__c = ACTIVITY.get(channel)[1]));
        }
        insert customers;
        result.customerRows = customers.size();

        List<Weekly_KPI__c> kpis = weeklyKpis(leads, startedByWeekChannel, today);
        insert kpis;
        result.kpiRows = kpis.size();
        return result;
    }

    /** 0 for the earlier week, 1 to 12 for the weeks; days is relative to today (negative = past). Days in the current partial week return size. */
    private static Integer weekIndex(Integer daysFromToday, Integer size) {
        Integer t = daysFromToday + 7 * WEEKS;
        if (t < 0) {
            return 0;
        }
        Integer q = (t - Math.mod(t, 7)) / 7 + 1;
        return Math.min(q, size);
    }

    /** Headline numbers per week, worked out from the seed Leads. Index 0 of the working arrays is the earlier week. */
    private static List<Weekly_KPI__c> weeklyKpis(List<Lead> leads, Map<String, Integer> startedByWeekChannel, Date today) {
        Integer size = WEEKS + 1;
        List<Integer> started = new List<Integer>(size);
        List<Integer> approvedCohort = new List<Integer>(size);
        List<Integer> decided = new List<Integer>(size);
        List<List<Integer>> days = new List<List<Integer>>();
        for (Integer i = 0; i < size; i++) {
            started[i] = 0; approvedCohort[i] = 0; decided[i] = 0; days.add(new List<Integer>());
        }
        for (Lead l : leads) {
            Integer wi = weekIndex(today.daysBetween(l.Started_On__c), size);
            started[wi]++;
            if (l.Application_Status__c == 'Approved') {
                approvedCohort[wi]++;
                days[wi].add(l.Started_On__c.daysBetween(l.Decision_Date__c));
                Integer di = weekIndex(today.daysBetween(l.Decision_Date__c), size);
                if (di > 0 && di < size) {
                    decided[di]++;
                }
            }
        }
        List<Weekly_KPI__c> rows = new List<Weekly_KPI__c>();
        List<Map<String, Decimal>> values = new List<Map<String, Decimal>>();
        for (Integer i = 0; i < size; i++) {
            Map<String, Decimal> v = new Map<String, Decimal>();
            v.put('New accounts approved', decided[i]);
            v.put('Applications started', started[i]);
            v.put('Approval rate %', started[i] == 0 ? 0 : (Decimal.valueOf(approvedCohort[i]) * 100 / started[i]).setScale(1));
            List<Integer> d = days[i];
            d.sort();
            Decimal total = 0;
            for (Integer x : d) { total += x; }
            v.put('Avg days to approve', d.isEmpty() ? 0 : (total / d.size()).setScale(1));
            v.put('P90 days to approve', d.isEmpty() ? 0 : d[Math.max(0, (Integer) Math.ceil(d.size() * 0.9) - 1)]);
            Decimal spend = 0;
            for (String channel : CHANNELS) {
                Integer s = startedByWeekChannel.get((i - 1) + '|' + channel);
                spend += spendFor(channel, s == null ? 0 : s, i - 1);
            }
            v.put('Cost per approved (ZAR)', approvedCohort[i] == 0 ? 0 : (spend / approvedCohort[i]).setScale(0));
            values.add(v);
        }
        // name, lower is better, in the strip
        List<List<Object>> defs = new List<List<Object>>{
            new List<Object>{ 'New accounts approved', false, true }, new List<Object>{ 'Applications started', false, true },
            new List<Object>{ 'Approval rate %', false, true }, new List<Object>{ 'Avg days to approve', true, true },
            new List<Object>{ 'Cost per approved (ZAR)', true, true }, new List<Object>{ 'P90 days to approve', true, false } };
        for (Integer i = 1; i < size; i++) {
            for (List<Object> def : defs) {
                String name = (String) def[0];
                rows.add(new Weekly_KPI__c(KPI__c = name, Week_Start__c = today.addDays(-7 * (WEEKS - (i - 1))),
                    Value__c = values[i].get(name), Previous_Value__c = values[i - 1].get(name),
                    Lower_Is_Better__c = (Boolean) def[1], Is_Strip__c = (Boolean) def[2], Is_Latest__c = i == size - 1));
            }
        }
        return rows;
    }

    /** Removes every simulated row and says how many Leads went. Real applications are never touched. */
    public static Summary removeAll() {
        Summary result = new Summary();
        result.leads = [SELECT COUNT() FROM Lead WHERE Is_Seed__c = true AND Email LIKE 'zzseed.%' AND IsConverted = false];
        clear();
        return result;
    }

    /** Deletes only seed rows: seed Leads (flag and email prefix) with their forms, and the three simulated objects. */
    public static void clear() {
        delete [SELECT Id FROM ApplicationForm WHERE Lead.Is_Seed__c = true AND Lead.Email LIKE 'zzseed.%'];
        delete [SELECT Id FROM Lead WHERE Is_Seed__c = true AND Email LIKE 'zzseed.%' AND IsConverted = false];
        delete [SELECT Id FROM Campaign_Result__c];
        delete [SELECT Id FROM Seed_Customer_Base__c];
        delete [SELECT Id FROM Weekly_KPI__c];
    }
}

# CoinIT demo script (10 minutes)

CoinIT is a fictional bank. Use made-up details only: never a real ID number, tax number or document.

## Before the audience arrives

1. Put two harmless pictures (JPG or PNG, any subject, no real documents) on the laptop: `id.jpg` and `mismatch.jpg`. The name matters: a proof called `mismatch.jpg` gives a different address.
2. Open the site in a private window: https://test9.my.site.com/coinit
3. In a normal window, sign in to Salesforce, open the app **CoinIT Back Office**, then **Leads** and the list view **CoinIT applications**.
4. For the officer part, in the same window open the app **CoinIT Onboarding**:
   - Officer app: https://test9.my.salesforce.com/lightning/app/c__CoinIT_Onboarding
   - KYC queue (Application Forms waiting for a decision): https://test9.my.salesforce.com/lightning/app/c__CoinIT_Onboarding/o/ApplicationForm/list?filterName=CoinIT_KYC_Queue
5. Optional check that the site works and the officer path runs: `node scripts/smoke/smoke.mjs`.

Details to type (the email starts with `zzdemo.` so that it can be removed afterwards):

| Field | Value |
| --- | --- |
| First name, Last name | Thandi, Demo |
| South African ID number | 9004129999085 |
| Email | zzdemo.thandi@example.com |
| Mobile number | 082 555 0101 |

## The walkthrough

### 0:00 The bank (1 minute)
- **Click:** nothing yet. Scroll the home page, then press **Open an account**.
- **Say:** "CoinIT is a made-up bank. This is its public website on Salesforce. Anyone can apply from a phone, without logging in."
- **They see:** the home page, then "Open your CoinIT account" and one question about residency.

### 1:00 About you (2 minutes)
- **Click:** **Yes**. Fill in the table above, answer the WhatsApp question **Yes** and tick the permission, keep **Everyday**, **Choose a file** `id.jpg`, then **Next: where you live**.
- **Say:** "We ask permission for WhatsApp and record it. The ID photo is shrunk in the browser before it is sent."
- **They see:** a reference like `CI-2026-123456` and a link to continue the application.
- **Say:** "The bank has the application from the first screen. The customer already has a reference."

### 3:00 Leave and come back (1 minute)
- **Click:** **Copy** under the link. Close the private window. Open a new private window and paste the link.
- **Say:** "Imagine the phone rang. The link brings them back. The ID number is only ever shown masked."
- **They see:** "Welcome back", the same reference and the screen **Where you live**.
- Keep the link private. Anyone who has it can open the application.

### 4:00 Where you live (1.5 minutes)
- **Click:** **Use my current location**, **Continue**, then allow it in the browser. Change one thing in the address.
- **Say:** "We ask in our own words first. The lookup is simulated: the position is never read, kept or sent."
- **They see:** "Simulated lookup" and a made-up address to check. If location is blocked, type any address.
- **Click:** **Bill**, today's date, **Choose a file** `mismatch.jpg`, then **Next: South African tax**.
- **Say:** "This proof of address will not agree with what we typed. Watch what the back office sees."

### 5:30 Tax (1.5 minutes)
- **Click:** tick the permission, **Look up my tax number**, **Yes, this is me**, **Next: foreign tax**. Answer **No** to both questions, then **Next: review**.
- **Say:** "Nobody has to find or type a tax number. With permission, we look it up. This service is simulated."
- **They see:** the request going out and a masked number. Open "What was sent and received" if they are technical.

### 7:00 Review and submit (1 minute)
- **Click:** point at **Edit**, tick the declaration, press **Submit**.
- **Say:** "Everything is on one page, and sensitive numbers stay masked."
- **They see:** "Application received" and the reference.

### 8:00 The back office (2 minutes)
- **Click:** the Salesforce window. Refresh **CoinIT applications** and open the lead with your reference.
- **Say:** "The same details are with the bank at once. Nothing was retyped."
- **They see:** the ID and address check panel: ID photo, proof of address and a drawn "official" portrait side by side. Then the details against the simulated Home Affairs record, and **Address check: Mismatch**, with "Check needed" at the top and the typed address next to the one read from the proof.
- **Say:** "Home Affairs and the document reading are simulated. The point is that a person sees the difference before approving."
- **Click:** the **Application Forms** tab, choose the list view **All Application Forms** and open the record with the highest number.
- **They see:** the Application Form created on submit, with the same panel.

### 10:00 The officer decides (optional, 3 minutes)
- **Click:** open the **KYC queue** link above. Open the form with your reference. The screen shows both photos, the ID check (the ID number is masked), screening and risk, then **Approve** or **Refer**.
- **Click:** **Approve**, add a note, **Next**.
- **They see:** "Approved" with the account number. The Account is a Person Account with an Everyday account at zero balance, and a banker task to offer an investment product. The Lead shows who decided, when and why.
- For a second application, choose **Refer** instead: the form is On Hold, the Lead is Under review and the customer sees Need More Info. No account is made.
- **Say:** "An agent can answer 'Where is my application?' once the customer gives their email and date of birth."

## Afterwards

Put the demo back. This deletes **every** Lead whose email starts with `zzdemo.`, with its Application Form, party profile, person Account, financial account and tasks, and restores Thandi Mokoena so she can be approved or referred again. It never touches records whose email starts with `zzseed.`:

    sf apex run -f scripts/apex/reset-demo.apex -o fsc-demo

`node scripts/smoke/smoke.mjs --sweep` does the same.

## Say if asked

- No money moves, no account is created and no external service is called.
- Emailing the resume link is built but switched off.
- Unfinished applications are deleted after 30 days, once the daily job is scheduled.

## CEO Monday (simulated demo data)

Dashboard: open the app **CoinIT Back Office**, tab **CEO Monday** (it opens the dashboard `CoinIT_CEO_Monday` in the folder CoinIT Reports; details in [demo-urls.md](demo-urls.md)). Before presenting, make sure the seed has been run: `sf apex run -f scripts/9-seed-ceo-report.apex -o <org>` (rerunnable; `scripts/10-remove-ceo-seed.apex` removes it). Refresh the dashboard first: it shows No data until refreshed, so run `scripts/refresh-ceo-dashboard.sh` (looks the dashboard up by name and refreshes it through the API; wait about a minute). Every tile says what its source is and "Simulated demo data". Real test applications show next to the made-up ones. Never call the figures real results.

### 60 second CEO walkthrough
1. **Top strip (0:00 to 0:10).** Click nothing; point at the strip. You see five big numbers with short titles (Approved, Started, Approval %, Days to OK, Cost/acct), each for the last 7 days, and a row under them (Chg ...) that shows the change as "% vs last wk", green when the move helps the bank: accounts approved, applications started, approval rate, days to approve, cost per approved account. Say: "These five numbers are my Monday. Up on volume, down on days and cost is good; green means good."
2. **Growth (0:10 to 0:25).** Point at the gauge and the weekly columns. "Last 7 days" always means the 7 days ending yesterday, so the gauge, the Approved tile and the last column show the same number. You see the gauge near the target of 15, 13 weeks with a mid-period bump and a dip, and App on top of the channel stack. Say: "We are close to 15 a week. App carries us; Influencer is the weakest."
3. **Funnel and speed (0:25 to 0:40).** Point at the funnel, give-up and mobile versus desktop tiles, then the speed line. You see where people stop, mobile losing more people early, days to approve falling from about 9 to about 6, and the ten oldest open applications with references. Say: "Most people we lose stop before the address step, and more on mobile. Approvals are getting faster. These ten need chasing today."
4. **Cost and risk (0:40 to 0:55).** Point at cost per approved, referrals by week, and the two gauges. You see App cheapest, Influencer many times dearer; a spike of ID mismatch referrals in week 9; manual review share (about 10 percent) and KYC pass rate (about 94 percent, green). Say: "Week 9 was the Home Affairs ID check outage, not a fraud wave. Move Influencer spend to App."
5. **Customers (0:55 to 1:00).** Point at the bottom row. You see 14,000 of 100,000 investment-ready (14.0 percent), first-month activation and early balances by channel. Say: "14 percent are investment-ready, a little better than the 12 you guessed. All of this is simulated demo data."

What to say, per person:
- **CEO:** the headline strip and the growth tiles. "One look on Monday: are we near 15 a week, and is anything moving the wrong way?"
- **CMO:** spend and cost per approved by channel. "App is cheapest per approved account, Influencer dearest. Move the money."
- **COO:** speed line, open over 3 days and the ten oldest. "Days to approve fall week by week; the list is today's chase list."
- **CRO:** referrals by reason and week, manual review, KYC pass rate, consent coverage. "The week 9 spike has a stated cause; consent coverage is the share of approved customers who agreed to WhatsApp."
- **CTO:** "Every tile reads a Summary or Matrix report, checked by `scripts/validate.sh`. Applications come from Leads, with the channel taken from the link; the rest is made-up campaign, weekly and customer data."

Live check: open `/open-account?channel=Email` on the site, submit an application, refresh the dashboard: it counts in the funnel and shows in the open list once it is older than 3 days.


## 1. Tests first
- [x] 1.1 `CoinitOnFileLookup_Test`: use `System.runAs`; cover wrong details, no consent, out-of-date proof (and the 90 day edge), planted Lead with the same email, converted Lead, consent record, no values in the output, several requests in one call, apply-page Attachments and Files, document date, application status

## 2. Build
- [x] 2.1 Lead fields `Reuse_Consent_At__c`, `Reuse_Consent_Version__c`
- [x] 2.2 `CoinitOnFileLookup` invocable action
- [x] 2.3 Permission set `CoinIT_Bank_OnFile`
- [x] 2.4 README demo notes with the Execute Anonymous snippet

## 3. Verify
- [x] 3.1 `scripts/validate.sh` passes

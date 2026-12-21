Built as recommended in line 2 of the proposal: 13 digits and a real date. AF-00000980 (month above 12) stays "No record".

- [x] `CoinitIdNumber.parse`: no check digit test; unknown citizenship digit reads "Not stated"
- [x] Tests moved and added (ID check, approve gate, on-file lookup, application submit)
- [x] README line and `application-intake` spec
- [x] `scripts/validate.sh` (2026-12-21: 197 of 197 tests pass, check only)
- [ ] Independent critic on the head sha
- [ ] PR to `dev`
- [ ] After deploy: see `home-affairs-always-found` (superseded)

Superseded on 2026-12-21 by `home-affairs-always-found`: only a blank ID number has no record, so AF-00000980 is expected to match too.

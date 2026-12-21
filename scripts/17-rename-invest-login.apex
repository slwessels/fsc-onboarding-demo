// STEP 2 of 2. Renames the site login of the same customer. Run after 16-rename-invest-customer.apex. Safe to run again.
// The password is not reset or read. The old login name stops working.
System.debug('Login: ' + CoinitInvestRename.login());

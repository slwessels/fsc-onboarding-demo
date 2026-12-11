# Add screen 2, "Where you live"

## Why
PRD 3 M2. The bank needs a residential address, saved on the application as it is completed.

## What changes
- New screen 2: street, suburb, city, province, postal code, saved on the same Lead (new Lead fields `Home_*__c`).
  The tax screens become 3 and 4. An unfinished application with no address opens at screen 2.
- "Use my current location": our own wording first, then the browser prompt. The coordinates are never read,
  stored or sent. The Apex lookup takes no input and returns a made-up address, labelled "simulated".
- The customer sees "Is this where you live?" and can edit every field. Denied or unavailable location: type it.
- New component `c/coinitAddress`, new Apex `CoinitAddressMock`, `saveAddress` on the application controller.
- Submit needs a saved address.
- Field access for back office only (`CoinIT_Bank_Demo`). Address columns on the "CoinIT applications" list.
  Guest and customer get access to the lookup class only;
  no new object or field access (the controller writes in system mode).

## Not in scope
Documents and proof of address (M3), review screen (M4), back office layout (M5), a real geocoding service.

## How you will check it
1. Open Open account, finish About you. You see screen 2, "Where you live".
2. Press "Use my current location", agree, allow the browser prompt. Made-up address fields fill in, marked "simulated", with "Is this where you live?".
3. Press it again in a private window and block location. You see a short message and can type the address.
4. Edit a field, press Next. You see South African tax.
5. In back office open Leads, list "CoinIT applications". That row shows the address you confirmed.

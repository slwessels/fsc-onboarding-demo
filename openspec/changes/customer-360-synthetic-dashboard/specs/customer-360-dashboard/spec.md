## ADDED Requirements
### Requirement: Customer 360 (synthetic) dashboard
The org SHALL have a dashboard "Customer 360 (synthetic)" with three tiles that read only synthetic data.

#### Scenario: Cost-to-income is clearly illustrative
- **WHEN** a user opens the dashboard after scripts/14-seed-customer-360.apex
- **THEN** the first tile shows 12 weeks of cost-to-income in percent, headed "Illustrative (synthetic data only)"

#### Scenario: Customer tiles use the simulated customer base
- **WHEN** the CEO Monday seed has run
- **THEN** "Products held per customer" and "Ready to invest, not yet investing" show values by channel

#### Scenario: Seed is safe to run again
- **WHEN** the seed runs twice, or the remove script runs
- **THEN** only Weekly_KPI__c rows with KPI "Cost-to-income % (illustrative)" are deleted or rebuilt

@IsTest
private class CoinitCeoMondayTab_Test {
    @IsTest
    static void returnsTheDashboardIdOrNullWhenNotVisible() {
        // The dashboard is deployed metadata and may not be visible inside a test; both answers are fine, an error is not.
        Id found = CoinitCeoMondayTab.dashboardId();
        if (found != null) {
            Assert.areEqual('CoinIT_CEO_Monday', [SELECT DeveloperName FROM Dashboard WHERE Id = :found].DeveloperName);
        }
        Assert.areEqual('CoinIT_CEO_Monday', CoinitCeoMondayTab.DASHBOARD);
    }
}

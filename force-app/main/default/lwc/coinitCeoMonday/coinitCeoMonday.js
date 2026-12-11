import { LightningElement, wire } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import dashboardId from '@salesforce/apex/CoinitCeoMondayTab.dashboardId';

// Tab "CEO Monday": a custom tab cannot point at a dashboard, so this opens it.
export default class CoinitCeoMonday extends NavigationMixin(LightningElement) {
    missing = false;
    id;

    @wire(dashboardId)
    found({ data, error }) {
        if (data) {
            this.id = data;
            this.open();
        } else if (data === null || error) {
            this.missing = true;
        }
    }

    open() {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: { recordId: this.id, objectApiName: 'Dashboard', actionName: 'view' }
        });
    }

    get hasId() {
        return !!this.id;
    }
}

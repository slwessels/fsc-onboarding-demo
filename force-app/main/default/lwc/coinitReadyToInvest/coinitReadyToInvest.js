import { LightningElement, wire } from 'lwc';
import getView from '@salesforce/apex/CoinitReadyToInvest.getView';

export default class CoinitReadyToInvest extends LightningElement {
    view;
    error;

    @wire(getView)
    loaded({ data, error }) {
        if (data) {
            this.view = data;
            this.error = undefined;
        } else if (error) {
            this.error = 'The list could not be loaded. Check you have access to the CoinIT Bank Demo permission set.';
        }
    }

    get loading() {
        return !this.view && !this.error;
    }

    get isEmpty() {
        return !!this.view && this.view.rows.length === 0;
    }

    get rows() {
        if (!this.view) {
            return [];
        }
        return this.view.rows.map((r) => ({
            ...r,
            key: r.accountId,
            url: '/lightning/r/Account/' + r.accountId + '/view',
            days: r.daysSince + (r.daysSince === 1 ? ' day' : ' days'),
            flagText: 'Resolve first: case ' + r.caseNumber,
            rowClass: r.hasIssue ? 'row issue' : 'row'
        }));
    }

    get longest() {
        return this.view ? this.view.longestWait + (this.view.longestWait === 1 ? ' day' : ' days') : '';
    }
}

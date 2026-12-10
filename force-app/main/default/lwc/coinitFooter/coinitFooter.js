import { LightningElement, api } from 'lwc';
import basePath from '@salesforce/community/basePath';

export default class CoinitFooter extends LightningElement {
    @api bankName = 'CoinIT';
    @api openAccountPath = '/open-account';
    @api investPath = '/invest';
    @api loginPath = '/login';

    get homeUrl() {
        return basePath + '/';
    }

    get openUrl() {
        return basePath + this.openAccountPath;
    }

    get investUrl() {
        return basePath + this.investPath;
    }

    get loginUrl() {
        return basePath + this.loginPath;
    }
}

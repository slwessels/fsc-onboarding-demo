import { LightningElement, api, wire } from 'lwc';
import getView from '@salesforce/apex/CoinitIdCheckController.getView';

const BADGES = { match: ['✓', 'ok'], mismatch: ['✗ Check', 'bad-badge'], info: ['', 'none'] };

export default class CoinitIdCheck extends LightningElement {
    @api recordId;
    view;
    failed;
    loading = true;

    @wire(getView, { recordId: '$recordId' })
    wired({ data, error }) {
        if (data) {
            this.view = data.hasLead ? data : undefined;
            this.noLeadFlag = !data.hasLead;
            this.failed = undefined;
            this.loading = false;
        } else if (error) {
            this.failed = error.body?.message ?? 'Could not load the ID check.';
            this.loading = false;
        }
    }

    noLeadFlag = false;

    get noLead() {
        return this.noLeadFlag && !this.loading;
    }

    get hasRows() {
        return this.view?.rows?.length > 0;
    }

    get rows() {
        return (this.view?.rows ?? []).map((r) => {
            const [badge, badgeClass] = BADGES[r.result] ?? BADGES.info;
            return { ...r, badge, badgeClass, rowClass: r.result === 'mismatch' ? 'differs' : '' };
        });
    }

    get verdictClass() {
        return this.view?.verdict?.startsWith('Details match') ? 'verdict good' : 'verdict warn';
    }

    get documentsText() {
        const docs = this.view?.documents ?? [];
        return docs.length ? docs.join(', ') : 'None yet';
    }
}

import { LightningElement, api } from 'lwc';
import getView from '@salesforce/apex/CoinitIdCheckController.getView';

const BADGES = { match: ['✓', 'ok'], mismatch: ['✗ Check', 'bad-badge'], info: ['', 'none'] };

const ADDRESS = {
    match: ['✓ Match', 'ok'],
    mismatch: ['✗ Mismatch', 'bad-badge'],
    none: ['Nothing to compare', 'muted']
};

export default class CoinitIdCheck extends LightningElement {
    view;
    failed;
    loading = true;

    // Imperative call: getView reads files and the simulated Home Affairs record on every open, so it is not cacheable.
    _recordId;

    @api
    get recordId() {
        return this._recordId;
    }
    set recordId(value) {
        this._recordId = value;
        this.load();
    }

    load() {
        if (!this._recordId) {
            return;
        }
        this.loading = true;
        getView({ recordId: this._recordId })
            .then((data) => {
                this.view = data.hasLead ? data : undefined;
                this.noLeadFlag = !data.hasLead;
                this.failed = undefined;
            })
            .catch((error) => {
                this.view = undefined;
                this.failed = error?.body?.message ?? 'Could not load the ID check.';
            })
            .finally(() => {
                this.loading = false;
            });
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

    get address() {
        const v = this.view ?? {};
        const [badge, badgeClass] = ADDRESS[v.addressResult] ?? ADDRESS.none;
        return {
            badge,
            badgeClass,
            differs: v.addressResult === 'mismatch',
            // The whole simulated read, shown under the rows so nothing is lost if it could not be split per field.
            read: v.addressResult === 'none' ? null : v.readAddress,
            proofType: v.proofType ?? 'not given',
            proofDate: v.proofDate ?? 'not given'
        };
    }

    // One row per field (Street to Postal code). The overall Match or Mismatch above still comes from the whole address.
    get addressRows() {
        const none = this.view?.addressResult === 'none';
        return (this.view?.addressRows ?? []).map((r) => {
            const [badge, badgeClass] = BADGES[r.result] ?? BADGES.info;
            return {
                ...r,
                given: r.given ?? 'Not given',
                official: r.official ?? (none ? 'No proof of address read' : 'Not read separately'),
                badge,
                badgeClass,
                rowClass: r.result === 'mismatch' ? 'differs' : ''
            };
        });
    }

    get verdictClass() {
        return this.view?.verdict?.startsWith('Details match') ? 'verdict good' : 'verdict warn';
    }
}

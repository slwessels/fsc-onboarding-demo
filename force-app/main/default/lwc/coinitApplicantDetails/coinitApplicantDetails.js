import { LightningElement, api } from 'lwc';
import getView from '@salesforce/apex/CoinitIdCheckController.getView';

const NOT_GIVEN = 'Not given';
const FROM_ID = 'Cannot be read from the ID number';

const row = (label, value, empty = NOT_GIVEN) => ({ label, value: value || empty });

/** ID capture and Personal details cards under the ID check panel. Read only: the verdict stays in coinitIdCheck. */
export default class CoinitApplicantDetails extends LightningElement {
    view;
    failed;
    loading = true;
    noLead = false;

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
                this.noLead = !data.hasLead;
                this.failed = undefined;
            })
            .catch((error) => {
                this.view = undefined;
                this.noLead = false;
                this.failed = error?.body?.message ?? 'Could not load the applicant details.';
            })
            .finally(() => {
                this.loading = false;
            });
    }

    get idRows() {
        const v = this.view;
        return [
            row('ID number', v.maskedId),
            row('Date of birth', v.birthDate, FROM_ID),
            row('Gender', v.gender, FROM_ID),
            row('Citizenship', v.citizenship, FROM_ID)
        ];
    }

    get personalRows() {
        const v = this.view;
        return [
            row('Name', v.applicant),
            row('Email', v.email),
            row('Mobile', v.mobile),
            row('WhatsApp', v.whatsapp),
            row('Home address', v.typedAddress),
            row('Account type', v.accountType)
        ];
    }

    get taxLines() {
        const lines = this.view.taxResidency ?? [];
        return (lines.length ? lines : [NOT_GIVEN]).map((text, index) => ({ key: `tax-${index}`, text }));
    }
}

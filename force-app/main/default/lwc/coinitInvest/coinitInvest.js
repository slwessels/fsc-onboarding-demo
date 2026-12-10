import { LightningElement } from 'lwc';
import submitInvestment from '@salesforce/apex/CoinitBankController.submitInvestment';

const GOALS = [
    { value: 'Rainy day', text: 'A safety net for the unexpected' },
    { value: 'Education', text: 'Study or training, for you or family' },
    { value: 'Retirement', text: 'A long-term nest egg' }
];

const RISKS = [
    { value: 'Cautious', text: 'Smaller swings, slower growth' },
    { value: 'Balanced', text: 'A middle path' },
    { value: 'Growth', text: 'Bigger swings, higher potential' }
];

const SOURCES = ['Salary', 'Business income', 'Savings', 'Investment returns', 'Pension or retirement payout', 'Sale of property or assets', 'Inheritance', 'Gift', 'Other'];

export default class CoinitInvest extends LightningElement {
    form = { monthlyAmount: 500, goal: 'Rainy day', risk: 'Balanced', sourceOfFunds: '', sourceDetail: '', sarsConsent: '', pepSelf: '', pepAssociate: '', pepDetails: '' };
    step = 1;
    busy = false;
    error;

    get isChoose() {
        return this.step === 1;
    }

    get isReview() {
        return this.step === 2;
    }

    get goals() {
        return GOALS.map((g) => ({ ...g, checked: g.value === this.form.goal }));
    }

    get risks() {
        return RISKS.map((r) => ({ ...r, checked: r.value === this.form.risk }));
    }

    get sources() {
        return SOURCES.map((value) => ({ value, selected: value === this.form.sourceOfFunds }));
    }

    get isOtherSource() {
        return this.form.sourceOfFunds === 'Other';
    }

    get pepSelfYes() {
        return this.form.pepSelf === 'Yes';
    }

    get pepSelfNo() {
        return this.form.pepSelf === 'No';
    }

    get pepAssociateYes() {
        return this.form.pepAssociate === 'Yes';
    }

    get pepAssociateNo() {
        return this.form.pepAssociate === 'No';
    }

    get isPep() {
        return this.pepSelfYes || this.pepAssociateYes;
    }

    get pepText() {
        return this.isPep ? 'Yes' : 'No';
    }

    get sarsConsentYes() {
        return this.form.sarsConsent === 'Yes';
    }

    get sarsConsentNo() {
        return this.form.sarsConsent === 'No';
    }

    get sliderValue() {
        return Math.min(10000, Math.max(50, Number(this.form.monthlyAmount) || 50));
    }

    get amountText() {
        return 'R ' + Number(this.form.monthlyAmount).toLocaleString('en-ZA', { maximumFractionDigits: 0 });
    }

    get confirmLabel() {
        return this.busy ? 'Sending…' : 'Confirm';
    }

    get stepOneClass() {
        return this.step === 1 ? 'on' : 'past';
    }

    get stepTwoClass() {
        return this.step === 2 ? 'on' : this.step > 2 ? 'past' : '';
    }

    get stepThreeClass() {
        return this.step === 3 ? 'on' : '';
    }

    handleChange(event) {
        const { name, value } = event.target;
        this.form = { ...this.form, [name]: name === 'monthlyAmount' ? Number(value) : value };
    }

    handleReview(event) {
        event.preventDefault();
        this.step = 2;
    }

    handleBack() {
        this.error = undefined;
        this.step = 1;
    }

    async handleConfirm() {
        this.busy = true;
        this.error = undefined;
        try {
            await submitInvestment({ ...this.form, pepSelf: this.pepSelfYes, pepAssociate: this.pepAssociateYes, sarsConsent: this.sarsConsentYes });
            this.step = 3;
        } catch (e) {
            this.error = e.body?.message ?? 'Something went wrong. Please try again.';
        } finally {
            this.busy = false;
        }
    }
}

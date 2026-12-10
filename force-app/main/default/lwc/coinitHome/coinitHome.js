import { LightningElement, api } from 'lwc';
import basePath from '@salesforce/community/basePath';

const FEE = 69;
const RATE = 0.08;

const rand = (n) => 'R ' + Number(n).toLocaleString('en-ZA', { minimumFractionDigits: 0, maximumFractionDigits: 0 });
const rand2 = (n) => 'R ' + Number(n).toLocaleString('en-ZA', { minimumFractionDigits: 2, maximumFractionDigits: 2 });

export default class CoinitHome extends LightningElement {
    @api bankName = 'CoinIT';
    @api headline = 'Banking that pays its own way';
    @api subheading = 'Open an account in minutes, then let your investments work to offset your fees.';
    @api openAccountPath = '/open-account';
    @api investPath = '/invest';

    balance = 20000;

    features = [
        { id: 'fees', title: 'Fee-neutral', text: 'Investment returns can help offset your banking fees.', icon: 'M23 6l-9.5 9.5-5-5L1 18M17 6h6v6' },
        { id: 'fast', title: 'Quick to open', text: 'Apply online from your phone with your ID or passport. No branch visit.', icon: 'M13 2L3 14h9l-1 8 10-12h-9l1-8z' },
        { id: 'card', title: 'Instant card', text: 'A virtual card the moment you are approved, ready for your wallet.', icon: 'M2 6a2 2 0 0 1 2-2h16a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2zM2 10h20' },
        { id: 'invest', title: 'Invest from R50', text: 'Pick a goal and a risk level, and start with a small monthly amount.', icon: 'M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zM12 7v10M9 10c0-1.1 1.3-2 3-2s3 .9 3 2-1.3 2-3 2-3 .9-3 2 1.3 2 3 2 3-.9 3-2' },
        { id: 'safe', title: 'You stay in control', text: 'Choose what you share and change it at any time.', icon: 'M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z' },
        { id: 'help', title: 'Help when you need it', text: 'Self-service answers around the clock, and a person for the rest.', icon: 'M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z' }
    ];

    steps = [
        { n: 1, title: 'Apply in minutes', text: 'Tell us who you are once. We keep it safe and never ask twice.' },
        { n: 2, title: 'We check it digitally', text: 'Your ID, address and consent are confirmed in the app, with a person reviewing anything unusual.' },
        { n: 3, title: 'Start investing', text: 'Once your account is open, choose a goal and let your money work.' }
    ];

    get openAccountUrl() {
        return basePath + this.openAccountPath;
    }

    get investUrl() {
        return basePath + this.investPath;
    }

    get monthlyReturn() {
        return (this.balance * RATE) / 12;
    }

    get offsetPct() {
        return Math.min(100, Math.round((this.monthlyReturn / FEE) * 100));
    }

    get balanceText() {
        return rand(this.balance);
    }

    get returnText() {
        return rand2(this.monthlyReturn);
    }

    get feeText() {
        return rand2(FEE);
    }

    get meterStyle() {
        return 'width:' + this.offsetPct + '%';
    }

    get meterLabel() {
        return this.offsetPct + ' percent of the monthly fee offset';
    }

    get offsetText() {
        if (this.offsetPct >= 100) {
            return 'Your monthly fee is fully offset in this illustration.';
        }
        return this.offsetPct + '% of the monthly fee is offset in this illustration.';
    }

    handleBalance(event) {
        this.balance = Number(event.target.value);
    }
}

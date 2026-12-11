import { LightningElement, api } from 'lwc';
import lookupAddress from '@salesforce/apex/CoinitAddressMock.lookup';

const BLANK = { street: '', suburb: '', city: '', province: '', postalCode: '' };
const PROVINCES = [
    'Eastern Cape',
    'Free State',
    'Gauteng',
    'KwaZulu-Natal',
    'Limpopo',
    'Mpumalanga',
    'North West',
    'Northern Cape',
    'Western Cape'
];

// Screen 2, "Where you live". The parent holds the address; every change is sent up as a whole address.
export default class CoinitAddress extends LightningElement {
    @api address;
    // idle, asking (our own wording), locating, found or failed
    state = 'idle';
    // Goes up whenever a pending lookup no longer counts, so a late answer is ignored.
    attempt = 0;

    @api
    reportValidity() {
        // Moving on settles the address: nothing may change it afterwards.
        this.cancelLookup();
        let ok = true;
        this.template.querySelectorAll('input, select').forEach((el) => {
            if (!el.reportValidity()) {
                ok = false;
            }
        });
        return ok;
    }

    disconnectedCallback() {
        this.attempt += 1;
    }

    get fields() {
        return { ...BLANK, ...this.address };
    }

    get provinces() {
        return PROVINCES.map((name) => ({ name, selected: name === this.fields.province }));
    }

    get noProvince() {
        return !this.fields.province;
    }

    get asking() {
        return this.state === 'asking';
    }

    get locating() {
        return this.state === 'locating';
    }

    get found() {
        return this.state === 'found';
    }

    get failed() {
        return this.state === 'failed';
    }

    get showButton() {
        return !this.asking;
    }

    emit(address) {
        this.dispatchEvent(new CustomEvent('change', { detail: address }));
    }

    handleInput(event) {
        this.cancelLookup();
        this.emit({ ...this.fields, [event.target.name]: event.target.value });
    }

    cancelLookup() {
        if (this.state === 'locating') {
            this.attempt += 1;
            this.state = 'idle';
        }
    }

    ask() {
        this.state = 'asking';
    }

    decline() {
        this.state = 'idle';
    }

    // The browser is only asked after "Continue". The position it returns is never read, kept or sent.
    locate() {
        const attempt = ++this.attempt;
        this.state = 'locating';
        try {
            navigator.geolocation.getCurrentPosition(
                () => this.fill(attempt),
                () => this.fail(attempt),
                { timeout: 10000 }
            );
        } catch (e) {
            // No location service in this browser.
            this.fail(attempt);
        }
    }

    async fill(attempt) {
        if (attempt !== this.attempt) {
            return;
        }
        try {
            const { street, suburb, city, province, postalCode } = await lookupAddress();
            if (attempt !== this.attempt) {
                return;
            }
            this.emit({ street, suburb, city, province, postalCode });
            this.state = 'found';
        } catch (e) {
            this.fail(attempt);
        }
    }

    fail(attempt) {
        if (attempt === this.attempt) {
            this.state = 'failed';
        }
    }

    clear() {
        this.emit({ ...BLANK });
        this.state = 'idle';
    }
}

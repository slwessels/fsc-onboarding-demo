import { LightningElement, api } from 'lwc';
import lookupAddress from '@salesforce/apex/CoinitAddressMock.lookup';

const BLANK = { street: '', suburb: '', city: '', province: '', postalCode: '' };
// How long we wait for a location. The browser's own timeout only starts after the customer answers its prompt.
const LOOKUP_SECONDS = 10;
const PARTS = ['street', 'suburb', 'city', 'province', 'postalCode'];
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
    /** True while the page is saving: the fields and buttons wait. */
    @api disabled = false;
    // idle, asking (our own wording), locating, replacing (typed text found), found or failed
    state = 'idle';
    failure = '';
    // What the lookup found, while we ask before replacing what the customer typed.
    pending;
    // What the lookup put in, and what was in those fields before it. Clearing undoes only this.
    filled;
    before;
    timer;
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
        this.stopTimer();
    }

    stopTimer() {
        clearTimeout(this.timer);
        this.timer = undefined;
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

    get replacing() {
        return this.state === 'replacing';
    }

    get busyLooking() {
        return this.disabled || this.locating;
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
        // Typing over the lookup's text makes that part the customer's own: clearing leaves it alone.
        this.emit({ ...this.fields, [event.target.name]: event.target.value });
    }

    cancelLookup() {
        if (this.state === 'locating' || this.state === 'replacing') {
            this.attempt += 1;
            this.stopTimer();
            this.pending = undefined;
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
        // If the prompt is ignored, the browser never answers: give up after a while and leave the fields alone.
        this.stopTimer();
        this.timer = setTimeout(() => {
            this.attempt += 1;
            this.fail(attempt, 'We did not get your location in time.');
        }, LOOKUP_SECONDS * 1000);
        try {
            navigator.geolocation.getCurrentPosition(
                () => this.fill(attempt),
                () => this.fail(attempt),
                { timeout: LOOKUP_SECONDS * 1000 }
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
            this.stopTimer();
            const found = { street, suburb, city, province, postalCode };
            if (PARTS.some((part) => String(this.fields[part] ?? '').trim())) {
                // The customer already typed something: ask before replacing it.
                this.pending = found;
                this.state = 'replacing';
                return;
            }
            this.apply(found);
        } catch (e) {
            this.fail(attempt);
        }
    }

    apply(found) {
        this.before = { ...this.fields };
        this.filled = { ...found };
        this.pending = undefined;
        this.emit({ ...found });
        this.state = 'found';
    }

    handleReplace() {
        if (this.pending) {
            this.apply(this.pending);
        }
    }

    handleKeep() {
        this.pending = undefined;
        this.state = 'idle';
    }

    fail(attempt, message) {
        if (attempt === this.attempt || message) {
            this.stopTimer();
            this.failure = message || 'We could not use your location.';
            this.state = 'failed';
        }
    }

    // Undoes the lookup: a part it filled goes back to what was there before, unless the customer has changed it since.
    clear() {
        const now = this.fields;
        const next = { ...now };
        PARTS.forEach((part) => {
            if (this.filled && now[part] === this.filled[part]) {
                next[part] = this.before?.[part] ?? '';
            }
        });
        this.emit(next);
        this.filled = undefined;
        this.before = undefined;
        this.state = 'idle';
    }
}

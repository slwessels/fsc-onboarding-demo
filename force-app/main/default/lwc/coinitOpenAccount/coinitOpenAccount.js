import { LightningElement } from 'lwc';
import isGuest from '@salesforce/user/isGuest';
import startApplication from '@salesforce/apex/CoinitApplicationController.start';
import saveAboutYou from '@salesforce/apex/CoinitApplicationController.saveAboutYou';
import saveAddress from '@salesforce/apex/CoinitApplicationController.saveAddress';
import saveSouthAfricanTax from '@salesforce/apex/CoinitApplicationController.saveSouthAfricanTax';
import resumeApplication from '@salesforce/apex/CoinitApplicationController.resume';
import resumeMine from '@salesforce/apex/CoinitApplicationController.resumeMine';
import submitApplication from '@salesforce/apex/CoinitApplicationController.submit';
import joinWaitingList from '@salesforce/apex/CoinitBankController.joinWaitingList';
import lookupTax from '@salesforce/apex/CoinitTaxLookupService.lookup';
import uploadDocument from '@salesforce/apex/CoinitDocumentController.upload';

// Where this browser remembers an unfinished application: only its reference and resume code.
const STORE_KEY = 'coinitApplication';
const LINK = /^#resume=(CI-\d{4}-\d{6})\.([0-9a-f]{64})$/;
const SA_ROW = { id: 'sa', country: 'South Africa' };
const US_ROW = { id: 'us', country: 'United States' };
const DOC_TYPES = [
    { value: 'ID document', text: 'ID card, smart card or passport photo page' },
    { value: 'Proof of address', text: 'A recent bill or bank statement' }
];
const BLANK = { firstName: '', lastName: '', email: '', mobile: '', idNumber: '', accountType: 'Everyday' };

// South African ID numbers carry a Luhn check digit.
function idLooksRight(id) {
    if (!/^\d{13}$/.test(id)) {
        return false;
    }
    let total = 0;
    for (let i = 0; i < 13; i++) {
        let n = Number(id[12 - i]);
        if (i % 2 === 1) {
            n *= 2;
            if (n > 9) {
                n -= 9;
            }
        }
        total += n;
    }
    return total % 10 === 0;
}

function mobileLooksRight(raw) {
    let digits = String(raw || '').replace(/\D/g, '');
    if (digits.startsWith('27') && digits.length === 11) {
        digits = digits.slice(2);
    } else if (digits.startsWith('0') && digits.length === 10) {
        digits = digits.slice(1);
    }
    return /^[6-8]\d{8}$/.test(digits);
}

export default class CoinitOpenAccount extends LightningElement {
    form = { ...BLANK };
    address = {};
    answers = {};
    waConsent = false;
    sa = { ...SA_ROW };
    us = { ...US_ROW };
    others = [{ id: 'other0' }];
    nextId = 1;
    declared = false;
    step = 1;
    done = false;
    busy = false;
    error;
    idError;
    reference = '';
    resumeCode = '';
    maskedId = '';
    restored = false;
    loading = false;
    linkProblem = false;
    alreadySubmitted = false;
    copyMessage = '';
    // Goes up whenever the form is cleared, so a late answer from the server is ignored.
    generation = 0;
    waitlisted = false;
    waitError;
    docType = 'ID document';
    uploading = false;
    uploadError;
    uploads = [];

    connectedCallback() {
        this.hashListener = () => this.openFromHash();
        window.addEventListener('hashchange', this.hashListener);
        this.restore();
    }

    disconnectedCallback() {
        window.removeEventListener('hashchange', this.hashListener);
    }

    // ----- save and resume -----
    // On load: the link first, then what this browser remembers, then a signed-in customer's own application.
    async restore() {
        if (window.location.hash.startsWith('#resume=')) {
            await this.openFromHash();
            return;
        }
        const stored = this.readStore();
        if (!stored && isGuest) {
            return;
        }
        const generation = this.generation;
        this.loading = true;
        let found = false;
        if (stored) {
            try {
                const data = await resumeApplication(stored);
                if (generation !== this.generation) {
                    return;
                }
                this.apply(data, stored.code);
                found = true;
            } catch (e) {
                // An old or expired copy in this browser is not an error: carry on.
            }
        }
        if (!found && !isGuest) {
            try {
                const data = await resumeMine();
                if (data && generation === this.generation) {
                    this.apply(data, data.resumeCode);
                }
            } catch (e) {
                // Nothing to resume: start fresh.
            }
        }
        if (generation === this.generation) {
            this.loading = false;
        }
    }

    async openFromHash() {
        const hash = window.location.hash;
        if (!hash.startsWith('#resume=')) {
            return;
        }
        const match = LINK.exec(hash);
        if (match && match[1] === this.reference && match[2] === this.resumeCode) {
            this.clearHash();
            return;
        }
        this.reset();
        const generation = this.generation;
        if (!match) {
            this.linkProblem = true;
            this.clearHash();
            return;
        }
        this.loading = true;
        try {
            const data = await resumeApplication({ reference: match[1], code: match[2] });
            if (generation !== this.generation) {
                return;
            }
            this.apply(data, match[2]);
            // Take the secret out of the address bar, but only once this browser has its own copy.
            if (this.alreadySubmitted || this.readStore()?.code === match[2]) {
                this.clearHash();
            }
        } catch (e) {
            if (generation !== this.generation) {
                return;
            }
            this.linkProblem = true;
            this.clearHash();
        }
        this.loading = false;
    }

    apply(data, code) {
        this.reference = data.reference;
        if (data.submitted) {
            this.alreadySubmitted = true;
            if (this.readStore()?.reference === data.reference) {
                this.forget();
            }
            return;
        }
        this.resumeCode = code;
        this.maskedId = data.maskedId || '';
        this.form = {
            ...BLANK,
            firstName: data.firstName ?? '',
            lastName: data.lastName ?? '',
            email: data.email ?? '',
            mobile: data.mobile ?? '',
            accountType: data.accountType ?? 'Everyday'
        };
        this.answers = { saResident: 'Yes', isWhatsApp: data.isWhatsApp ? 'Yes' : 'No' };
        this.waConsent = data.whatsAppConsent === true;
        this.sa = { ...SA_ROW, ...this.savedTax(data.southAfricanTaxJson) };
        this.address = {
            street: data.street ?? '',
            suburb: data.suburb ?? '',
            city: data.city ?? '',
            province: data.province ?? '',
            postalCode: data.postalCode ?? ''
        };
        this.step = Math.min(Math.max(data.step || 1, 1), 4);
        this.restored = true;
        this.remember();
    }

    // The saved South African answer: a confirmed masked number, or the reason there is none.
    savedTax(json) {
        try {
            const saved = JSON.parse(json || '{}');
            if (saved.taxNumber) {
                return { kept: saved.taxNumber };
            }
            return saved.noTinReason ? { skip: true, noTinReason: saved.noTinReason, explanation: saved.explanation } : {};
        } catch (e) {
            return {};
        }
    }

    // Storage can be blocked (private windows, site settings), so every use is guarded.
    readStore() {
        try {
            const saved = JSON.parse(window.localStorage.getItem(STORE_KEY));
            return saved?.reference && saved?.code ? { reference: saved.reference, code: saved.code } : null;
        } catch (e) {
            return null;
        }
    }

    remember() {
        try {
            window.localStorage.setItem(STORE_KEY, JSON.stringify({ reference: this.reference, code: this.resumeCode }));
        } catch (e) {
            // The resume link on screen still works.
        }
    }

    forget() {
        try {
            window.localStorage.removeItem(STORE_KEY);
        } catch (e) {
            // Nothing was stored.
        }
    }

    clearHash() {
        try {
            window.history.replaceState(window.history.state, '', window.location.pathname + window.location.search);
        } catch (e) {
            // Leaving the link in the address bar does no harm.
        }
    }

    reset() {
        this.generation += 1;
        this.form = { ...BLANK };
        this.address = {};
        this.answers = {};
        this.waConsent = false;
        this.sa = { ...SA_ROW };
        this.us = { ...US_ROW };
        this.others = [{ id: 'other0' }];
        this.declared = false;
        this.step = 1;
        this.done = false;
        this.busy = false;
        this.loading = false;
        this.error = undefined;
        this.idError = undefined;
        this.reference = '';
        this.resumeCode = '';
        this.maskedId = '';
        this.restored = false;
        this.linkProblem = false;
        this.alreadySubmitted = false;
        this.copyMessage = '';
        this.uploads = [];
        this.uploadError = undefined;
    }

    // The old application stays on the server until it expires.
    startAgain() {
        this.forget();
        this.clearHash();
        this.reset();
    }

    get showSaved() {
        return Boolean(this.resumeCode) && !this.done;
    }

    get resumeLink() {
        return `${window.location.origin}${window.location.pathname}#resume=${this.reference}.${this.resumeCode}`;
    }

    async copyLink() {
        const input = this.template.querySelector('.resume-link');
        try {
            await navigator.clipboard.writeText(this.resumeLink);
            this.copyMessage = 'Link copied.';
        } catch (e) {
            input.select();
            this.copyMessage = 'Select the link and copy it.';
        }
    }

    selectLink(event) {
        event.target.select();
    }

    get idRequired() {
        return !this.maskedId;
    }

    // ----- answers -----
    get saYes() {
        return this.answers.saResident === 'Yes';
    }

    get saNo() {
        return this.answers.saResident === 'No';
    }

    get waYes() {
        return this.answers.isWhatsApp === 'Yes';
    }

    get waNo() {
        return this.answers.isWhatsApp === 'No';
    }

    get usYes() {
        return this.answers.usPerson === 'Yes';
    }

    get usNo() {
        return this.answers.usPerson === 'No';
    }

    get elseYes() {
        return this.answers.elsewhere === 'Yes';
    }

    get elseNo() {
        return this.answers.elsewhere === 'No';
    }

    get isEveryday() {
        return this.form.accountType === 'Everyday';
    }

    get isSavings() {
        return this.form.accountType === 'Savings';
    }

    handleAnswer(event) {
        this.answers = { ...this.answers, [event.target.name]: event.target.value };
        if (event.target.name === 'isWhatsApp' && event.target.value === 'No') {
            this.waConsent = false;
        }
    }

    handleWaConsent(event) {
        this.waConsent = event.target.checked;
    }

    handleChange(event) {
        this.form = { ...this.form, [event.target.name]: event.target.value };
        this.idError = undefined;
    }

    handleAddress(event) {
        // A field's own change event has no detail: only take the component's whole address.
        if (event.detail) {
            this.address = event.detail;
        }
    }

    handleDeclared(event) {
        this.declared = event.target.checked;
    }

    // ----- steps -----
    get isStep1() {
        return this.step === 1;
    }

    get isStep2() {
        return this.step === 2;
    }

    get isStep3() {
        return this.step === 3;
    }

    get isStep4() {
        return this.step === 4;
    }

    stepClass(n) {
        return this.step === n ? 'on' : this.step > n ? 'past' : '';
    }

    get step1Class() {
        return this.stepClass(1);
    }

    get step2Class() {
        return this.stepClass(2);
    }

    get step3Class() {
        return this.stepClass(3);
    }

    get step4Class() {
        return this.stepClass(4);
    }

    formIsValid() {
        let ok = true;
        this.template.querySelectorAll('form input, form select').forEach((el) => {
            if (!el.reportValidity()) {
                ok = false;
            }
        });
        // The address fields live in the child component.
        const address = this.template.querySelector('c-coinit-address');
        if (address && !address.reportValidity()) {
            ok = false;
        }
        return ok;
    }

    get nextLabel() {
        if (this.busy) {
            return 'Saving…';
        }
        return ['Next: where you live', 'Next: South African tax', 'Next: foreign tax'][this.step - 1];
    }

    // Each Next saves the screen. We only move on once the server has it.
    async goNext() {
        this.error = undefined;
        this.idError = undefined;
        if (this.busy || !this.formIsValid()) {
            return;
        }
        if (this.step === 1) {
            const keepId = !this.form.idNumber && this.maskedId;
            if (!keepId && !idLooksRight(this.form.idNumber)) {
                this.idError = 'Please check your ID number. It should be 13 digits. For this demo, use a made-up number.';
                return;
            }
            if (!mobileLooksRight(this.form.mobile)) {
                this.idError = 'Please enter a South African mobile number, for example 082 555 0101.';
                return;
            }
        }
        if (this.step === 3) {
            const pending = this.rowsFor(this.selected.filter((row) => row.id === 'sa'));
            if (pending) {
                this.error = pending;
                return;
            }
        }
        const generation = this.generation;
        this.busy = true;
        try {
            if (this.step === 1) {
                await this.saveStepOne(generation);
            } else if (this.step === 2) {
                await saveAddress({ reference: this.reference, code: this.resumeCode, ...this.address });
            } else if (this.step === 3) {
                await saveSouthAfricanTax({
                    reference: this.reference,
                    code: this.resumeCode,
                    answerJson: JSON.stringify(this.taxAnswer(this.sa))
                });
            }
            if (generation === this.generation) {
                this.step += 1;
            }
        } catch (e) {
            if (generation === this.generation) {
                this.error = e.body?.message ?? 'We could not save that. Please try again.';
            }
        } finally {
            if (generation === this.generation) {
                this.busy = false;
            }
        }
    }

    async saveStepOne(generation) {
        const fields = {
            firstName: this.form.firstName,
            lastName: this.form.lastName,
            email: this.form.email,
            mobile: this.form.mobile,
            idNumber: this.form.idNumber,
            accountType: this.form.accountType,
            isWhatsApp: this.waYes,
            whatsAppConsent: this.waYes && this.waConsent
        };
        if (this.resumeCode) {
            await saveAboutYou({ reference: this.reference, code: this.resumeCode, ...fields });
        } else {
            const started = await startApplication(fields);
            if (generation !== this.generation) {
                return;
            }
            this.reference = started.reference;
            this.resumeCode = started.resumeCode;
            this.remember();
        }
        if (this.form.idNumber) {
            this.maskedId = '*********' + this.form.idNumber.slice(-4);
        }
    }

    goBack() {
        this.error = undefined;
        this.step = Math.max(1, this.step - 1);
    }

    // What is stored for one country: the masked number the customer confirmed, or a reason.
    taxAnswer(row) {
        if (row.kept) {
            return { taxNumber: row.kept };
        }
        if (row.lookup?.status === 'Found' && row.confirmed === 'Yes') {
            return { taxNumber: `${row.lookup.maskedTaxNumber} (looked up, ref ${row.lookup.requestId})` };
        }
        return { noTinReason: row.noTinReason, explanation: row.explanation };
    }

    // Returns a message if a row is neither confirmed from the lookup nor given a reason.
    rowsFor(list) {
        const pending = list.find((row) => !row.kept && !(row.lookup?.status === 'Found' && row.confirmed === 'Yes') && !row.noTinReason);
        return pending ? `Please look up and confirm your ${pending.country || 'tax'} number, or choose a reason if you do not have one.` : undefined;
    }

    // ----- tax rows -----
    get selected() {
        return [this.sa, ...(this.usYes ? [this.us] : []), ...(this.elseYes ? this.others : [])];
    }

    get rows() {
        return this.selected.map((row) => {
            const isUs = row.id === 'us';
            const lookup = row.lookup;
            const found = lookup?.status === 'Found';
            const rejected = row.confirmed === 'No';
            const needsReason = Boolean(row.skip) || (lookup && (!found || rejected));
            return {
                ...row,
                fixed: isUs || row.id === 'sa',
                sourceName: this.sourceName(row.country),
                showConsent: !lookup && !row.skip && !row.looking && !row.kept,
                canLookUpInstead: Boolean(row.skip),
                reasonA: row.noTinReason === 'A',
                reasonB: row.noTinReason === 'B',
                reasonC: row.noTinReason === 'C',
                lookupDisabled: !row.consent || row.looking,
                lookupLabel: 'Look up my tax number',
                hasResult: Boolean(lookup) && !row.skip,
                found,
                awaitingConfirm: found && !row.confirmed,
                isConfirmed: found && row.confirmed === 'Yes',
                matchClass: found ? 'done' : 'miss',
                matchText: found ? 'A match was found' : 'No match was found',
                needsReason,
                needsExplanation: needsReason && row.noTinReason === 'B'
            };
        });
    }

    get visibleRows() {
        if (this.step === 3) {
            return this.rows.filter((row) => row.id === 'sa');
        }
        return this.step === 4 ? this.rows.filter((row) => row.id !== 'sa') : [];
    }

    get canAddCountry() {
        return this.elseYes && this.others.length < 3;
    }

    sourceName(country) {
        const c = (country || '').toLowerCase().replace('.', '');
        if (c === 'south africa') {
            return 'SARS eFiling (simulated)';
        }
        if (['us', 'usa', 'united states', 'united states of america'].includes(c)) {
            return 'the IRS (simulated)';
        }
        return 'the tax authority (simulated)';
    }

    updateRow(id, patch) {
        const apply = (row) => (row.id === id ? { ...row, ...patch } : row);
        this.sa = apply(this.sa);
        this.us = apply(this.us);
        this.others = this.others.map(apply);
    }

    findRow(id) {
        return this.selected.find((row) => row.id === id);
    }

    handleRow(event) {
        const { id, field } = event.target.dataset;
        this.updateRow(id, { [field]: event.target.value });
    }

    addCountry() {
        this.others = [...this.others, { id: `other${this.nextId++}` }];
    }

    handleConsent(event) {
        this.updateRow(event.target.dataset.id, { consent: event.target.checked, lookupError: undefined });
    }

    handleSkip(event) {
        this.updateRow(event.target.dataset.id, { skip: true, lookup: undefined, confirmed: undefined });
    }

    // Throw away a saved or chosen answer and look the number up again.
    handleChangeAnswer(event) {
        this.updateRow(event.target.dataset.id, {
            kept: undefined,
            skip: false,
            noTinReason: undefined,
            explanation: undefined,
            lookup: undefined,
            confirmed: undefined,
            consent: false
        });
    }

    handleConfirmYes(event) {
        this.updateRow(event.target.dataset.id, { confirmed: 'Yes' });
    }

    handleConfirmNo(event) {
        this.updateRow(event.target.dataset.id, { confirmed: 'No' });
    }

    async handleLookup(event) {
        const id = event.target.dataset.id;
        const row = this.findRow(id);
        if (!row?.consent) {
            return;
        }
        if (!row.country || !this.form.email) {
            this.updateRow(id, { lookupError: 'Please enter your email in step 1 and the country first.' });
            return;
        }
        this.updateRow(id, { looking: true, lookupError: undefined });
        try {
            const [result] = await Promise.all([lookupTax({ country: row.country, email: this.form.email, consent: true }), new Promise((resolve) => setTimeout(resolve, 1200))]);
            this.updateRow(id, { looking: false, lookup: result, confirmed: undefined });
        } catch (e) {
            this.updateRow(id, { looking: false, lookupError: e.body?.message ?? 'The lookup did not work. Please try again.' });
        }
    }

    // ----- submit -----
    get buttonLabel() {
        return this.busy ? 'Sending…' : 'Open my account';
    }

    async handleSubmit(event) {
        event.preventDefault();
        if (this.busy || this.step !== 4) {
            return;
        }
        const message = this.rowsFor(this.selected);
        if (message) {
            this.error = message;
            return;
        }
        const generation = this.generation;
        this.busy = true;
        this.error = undefined;
        try {
            await submitApplication({
                reference: this.reference,
                code: this.resumeCode,
                usPerson: this.usYes,
                residenciesJson: JSON.stringify(this.selected.map((row) => ({ country: row.country, ...this.taxAnswer(row) }))),
                declared: this.declared
            });
            this.forget();
            this.clearHash();
            if (generation === this.generation) {
                this.done = true;
                this.resumeCode = '';
            }
        } catch (e) {
            if (generation === this.generation) {
                this.error = e.body?.message ?? 'Something went wrong. Please try again.';
            }
        } finally {
            if (generation === this.generation) {
                this.busy = false;
            }
        }
    }

    // ----- waiting list (not a South African resident) -----
    async handleWaitlist(event) {
        event.preventDefault();
        const els = event.target.elements;
        this.busy = true;
        this.waitError = undefined;
        try {
            await joinWaitingList({ name: els.waitName.value, email: els.waitEmail.value });
            this.waitlisted = true;
        } catch (e) {
            this.waitError = e.body?.message ?? 'Something went wrong. Please try again.';
        } finally {
            this.busy = false;
        }
    }

    // ----- documents: phone camera or file, shrunk before upload -----
    get docTypes() {
        return DOC_TYPES.map((t) => ({ ...t, checked: t.value === this.docType }));
    }

    get hasUploads() {
        return this.uploads.length > 0;
    }

    handleDocType(event) {
        this.docType = event.target.value;
    }

    async handleFile(event) {
        const input = event.target;
        const file = input.files && input.files[0];
        if (!file) {
            return;
        }
        this.uploading = true;
        this.uploadError = undefined;
        try {
            const base64 = await this.shrink(file);
            await uploadDocument({
                reference: this.reference,
                email: this.form.email,
                docType: this.docType,
                fileName: file.name,
                base64
            });
            this.uploads = [...this.uploads, { key: `u${this.uploads.length}`, label: `${this.docType} added` }];
        } catch (e) {
            this.uploadError = e.body?.message ?? e.message ?? 'The upload did not work. Please try again.';
        } finally {
            this.uploading = false;
            input.value = '';
        }
    }

    // Resize to at most 1600 pixels and save as a JPEG so a phone photo uploads quickly.
    async shrink(file) {
        const bitmap = await createImageBitmap(file, { imageOrientation: 'from-image' });
        const scale = Math.min(1, 1600 / Math.max(bitmap.width, bitmap.height));
        const canvas = document.createElement('canvas');
        canvas.width = Math.round(bitmap.width * scale);
        canvas.height = Math.round(bitmap.height * scale);
        canvas.getContext('2d').drawImage(bitmap, 0, 0, canvas.width, canvas.height);
        const dataUrl = canvas.toDataURL('image/jpeg', 0.82);
        return dataUrl.split(',')[1];
    }
}

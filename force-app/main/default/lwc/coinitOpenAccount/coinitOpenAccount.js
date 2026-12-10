import { LightningElement } from 'lwc';
import isGuest from '@salesforce/user/isGuest';
import submitApplication from '@salesforce/apex/CoinitBankController.submitApplicationJson';
import joinWaitingList from '@salesforce/apex/CoinitBankController.joinWaitingList';
import getDraft from '@salesforce/apex/CoinitDraftController.getDraft';
import saveDraft from '@salesforce/apex/CoinitDraftController.saveDraft';
import completeDraft from '@salesforce/apex/CoinitDraftController.completeDraft';
import discardDraft from '@salesforce/apex/CoinitDraftController.discardDraft';
import lookupTax from '@salesforce/apex/CoinitTaxLookupService.lookup';
import uploadDocument from '@salesforce/apex/CoinitDocumentController.upload';

const SAVE_DELAY_MS = 1500;
// Only these plain answers are saved with a draft. ID number, tax details and WhatsApp permission are never saved.
const SAVED_ANSWERS = ['saResident', 'isWhatsApp', 'usPerson', 'elsewhere'];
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
    answers = {};
    waConsent = false;
    sa = { id: 'sa', country: 'South Africa' };
    us = { id: 'us', country: 'United States' };
    others = [{ id: 'other0' }];
    nextId = 1;
    declared = false;
    step = 1;
    done = false;
    busy = false;
    error;
    idError;
    reference = '';
    restored = false;
    restoredAt = '';
    saveTimer;
    waitlisted = false;
    waitError;
    docType = 'ID document';
    uploading = false;
    uploadError;
    uploads = [];

    async connectedCallback() {
        if (isGuest) {
            return;
        }
        try {
            const draft = await getDraft();
            if (draft) {
                const saved = this.safeSaved(draft.payload);
                this.form = {
                    ...BLANK,
                    firstName: draft.firstName ?? '',
                    lastName: draft.lastName ?? '',
                    email: draft.email ?? '',
                    mobile: saved.mobile ?? '',
                    accountType: draft.accountType ?? 'Everyday'
                };
                this.answers = saved.answers;
                this.step = this.answers.saResident === 'Yes' ? Math.min(Math.max(draft.step || 1, 1), 3) : 1;
                this.restoredAt = new Date(draft.savedAt).toLocaleDateString('en-ZA', { day: 'numeric', month: 'long' });
                this.restored = true;
            }
        } catch (e) {
            // No draft is not an error for the customer: they simply start fresh.
        }
    }

    disconnectedCallback() {
        clearTimeout(this.saveTimer);
    }

    safeSaved(payload) {
        try {
            const parsed = JSON.parse(payload || '{}');
            const saved = parsed.answers || {};
            const answers = SAVED_ANSWERS.reduce((out, key) => (saved[key] === 'Yes' || saved[key] === 'No' ? { ...out, [key]: saved[key] } : out), {});
            return { answers, mobile: typeof parsed.mobile === 'string' ? parsed.mobile.slice(0, 20) : '' };
        } catch (e) {
            return { answers: {}, mobile: '' };
        }
    }

    queueSave() {
        if (isGuest || this.done || this.answers.saResident !== 'Yes') {
            return;
        }
        clearTimeout(this.saveTimer);
        this.saveTimer = setTimeout(() => this.persist(), SAVE_DELAY_MS);
    }

    async persist() {
        const answers = SAVED_ANSWERS.reduce((out, key) => (this.answers[key] ? { ...out, [key]: this.answers[key] } : out), {});
        try {
            await saveDraft({
                firstName: this.form.firstName,
                lastName: this.form.lastName,
                email: this.form.email,
                accountType: this.form.accountType,
                step: this.step,
                payload: JSON.stringify({ answers, mobile: this.form.mobile })
            });
        } catch (e) {
            // Saving is a convenience. Never block the form because it failed.
        }
    }

    async startAgain() {
        clearTimeout(this.saveTimer);
        try {
            await discardDraft();
        } catch (e) {
            // ignore: a stale draft is harmless
        }
        this.form = { ...BLANK };
        this.answers = {};
        this.waConsent = false;
        this.step = 1;
        this.restored = false;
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
        this.queueSave();
    }

    handleWaConsent(event) {
        this.waConsent = event.target.checked;
    }

    handleChange(event) {
        this.form = { ...this.form, [event.target.name]: event.target.value };
        this.idError = undefined;
        this.queueSave();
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

    formIsValid() {
        let ok = true;
        this.template.querySelectorAll('form input, form select').forEach((el) => {
            if (!el.reportValidity()) {
                ok = false;
            }
        });
        return ok;
    }

    goNext() {
        this.error = undefined;
        if (!this.formIsValid()) {
            return;
        }
        if (this.step === 1) {
            if (!idLooksRight(this.form.idNumber)) {
                this.idError = 'Please check your ID number. It should be 13 digits. For this demo, use a made-up number.';
                return;
            }
            if (!mobileLooksRight(this.form.mobile)) {
                this.idError = 'Please enter a South African mobile number, for example 082 555 0101.';
                return;
            }
        }
        if (this.step === 2) {
            const pending = this.rowsFor(this.selected.filter((row) => row.id === 'sa'));
            if (pending) {
                this.error = pending;
                return;
            }
        }
        this.step += 1;
        this.queueSave();
    }

    goBack() {
        this.error = undefined;
        this.step = Math.max(1, this.step - 1);
        this.queueSave();
    }

    // Returns a message if a row is neither confirmed from the lookup nor given a reason.
    rowsFor(list) {
        const pending = list.find((row) => !(row.lookup?.status === 'Found' && row.confirmed === 'Yes') && !row.noTinReason);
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
                showConsent: !lookup && !row.skip && !row.looking,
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
        if (this.step === 2) {
            return this.rows.filter((row) => row.id === 'sa');
        }
        return this.step === 3 ? this.rows.filter((row) => row.id !== 'sa') : [];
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
        const message = this.rowsFor(this.selected);
        if (message) {
            this.error = message;
            return;
        }
        this.busy = true;
        this.error = undefined;
        try {
            this.reference = await submitApplication({
                firstName: this.form.firstName,
                lastName: this.form.lastName,
                email: this.form.email,
                accountType: this.form.accountType,
                usPerson: this.usYes,
                residenciesJson: JSON.stringify(
                    this.selected.map((row) => {
                        const looked = row.lookup?.status === 'Found' && row.confirmed === 'Yes';
                        return {
                            country: row.country,
                            taxNumber: looked ? `${row.lookup.maskedTaxNumber} (looked up, ref ${row.lookup.requestId})` : undefined,
                            noTinReason: looked ? undefined : row.noTinReason,
                            explanation: looked ? undefined : row.explanation
                        };
                    })
                ),
                declared: this.declared,
                idNumber: this.form.idNumber,
                mobile: this.form.mobile,
                isWhatsApp: this.waYes,
                whatsAppConsent: this.waYes && this.waConsent
            });
            clearTimeout(this.saveTimer);
            this.done = true;
            if (!isGuest) {
                completeDraft().catch(() => {});
            }
        } catch (e) {
            this.error = e.body?.message ?? 'Something went wrong. Please try again.';
        } finally {
            this.busy = false;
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

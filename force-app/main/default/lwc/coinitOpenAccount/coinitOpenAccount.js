import { LightningElement } from 'lwc';
import isGuest from '@salesforce/user/isGuest';
import startApplication from '@salesforce/apex/CoinitApplicationController.start';
import saveAboutYou from '@salesforce/apex/CoinitApplicationController.saveAboutYou';
import saveAddress from '@salesforce/apex/CoinitApplicationController.saveAddress';
import saveSouthAfricanTax from '@salesforce/apex/CoinitApplicationController.saveSouthAfricanTax';
import saveForeignTax from '@salesforce/apex/CoinitApplicationController.saveForeignTax';
import resumeApplication from '@salesforce/apex/CoinitApplicationController.resume';
import resumeMine from '@salesforce/apex/CoinitApplicationController.resumeMine';
import submitApplication from '@salesforce/apex/CoinitApplicationController.submit';
import joinWaitingList from '@salesforce/apex/CoinitBankController.joinWaitingList';
import lookupTax from '@salesforce/apex/CoinitTaxLookupService.lookup';
import documentStatus from '@salesforce/apex/CoinitDocumentController.status';

// Where this browser remembers an unfinished application: only its reference and resume code.
const STORE_KEY = 'coinitApplication';
const LINK = /^#resume=(CI-\d{4}-\d{6})\.([0-9a-f]{64})$/;
const SA_ROW = { id: 'sa', country: 'South Africa' };
const US_ROW = { id: 'us', country: 'United States' };
const BLANK = { firstName: '', lastName: '', email: '', mobile: '', idNumber: '', accountType: 'Everyday' };
const REVIEW = 5;
const LINK_PROBLEM = 'We could not open that link. It may be wrong, or the application may have expired. You can start a new application below.';
const NOT_GIVEN = 'Not given';
const NO_PREVIEW = 'Saved. No preview after you reopen, to protect your ID number.';
const REASONS = {
    A: 'The country does not issue tax numbers',
    B: 'I cannot get one',
    C: 'The country does not require it to be collected'
};

// Whatever is stored, only the last four digits of a tax number are ever put on the review.
function maskTax(value) {
    return '******' + String(value).split(' ')[0].replace(/\D/g, '').slice(-4);
}

// A random key for one start. If the reply is lost and the customer presses Next again, the same key makes the server
// give back the same application instead of a second one.
function newStartKey() {
    const bytes = new Uint8Array(16);
    window.crypto.getRandomValues(bytes);
    return Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
}

function item(label, value) {
    return { key: label, label, value: value || NOT_GIVEN };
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
    // True while a screen is open from the review: saving it goes straight back.
    editing = false;
    // What the server says about the documents, asked each time the review opens.
    documents = {};
    statusRequest = 0;
    // Data URLs of photos sent in this visit, by kind. Photos are never fetched back from the server.
    photos = {};
    // File names of PDFs sent in this visit, by kind: a PDF has no preview, so the review shows an icon and the name.
    pdfNames = {};
    done = false;
    busy = false;
    photoBusy = false; // a photo is being shrunk or sent
    startKey = '';
    linkText = LINK_PROBLEM;
    linkFallback = false;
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

    connectedCallback() {
        this.hashListener = () => this.openFromHash();
        window.addEventListener('hashchange', this.hashListener);
        this.restore();
    }

    disconnectedCallback() {
        window.removeEventListener('hashchange', this.hashListener);
    }

    // The server answers a bad try with a plain message instead of an error, so that it can count wrong codes.
    async openApplication(reference, code) {
        const data = await resumeApplication({ reference, code });
        if (data.problem) {
            throw { problemText: data.problem };
        }
        return data;
    }

    get locked() {
        return this.busy || this.photoBusy;
    }

    handleDocumentBusy(event) {
        this.photoBusy = event.detail.busy;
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
                const data = await this.openApplication(stored.reference, stored.code);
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
        this.loading = true;
        let problem = LINK_PROBLEM;
        if (match) {
            try {
                const data = await this.openApplication(match[1], match[2]);
                if (generation !== this.generation) {
                    return;
                }
                this.apply(data, match[2]);
                // Take the secret out of the address bar, but only once this browser has its own copy.
                if (this.alreadySubmitted || this.readStore()?.code === match[2]) {
                    this.clearHash();
                }
                this.loading = false;
                return;
            } catch (e) {
                if (generation !== this.generation) {
                    return;
                }
                problem = e?.problemText ?? LINK_PROBLEM;
            }
        }
        // A bad link falls back to the application this browser already has, and says so.
        const stored = this.readStore();
        if (stored && !(match && stored.reference === match[1] && stored.code === match[2])) {
            try {
                const data = await this.openApplication(stored.reference, stored.code);
                if (generation !== this.generation) {
                    return;
                }
                this.apply(data, stored.code);
                this.linkFallback = true;
                this.clearHash();
                this.loading = false;
                return;
            } catch (e) {
                if (generation !== this.generation) {
                    return;
                }
            }
        }
        this.linkText = problem;
        this.linkProblem = true;
        this.clearHash();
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
        this.sa = { ...SA_ROW, ...this.savedTax(this.parsed(data.southAfricanTaxJson, {})) };
        this.restoreForeign(data);
        this.address = {
            street: data.street ?? '',
            suburb: data.suburb ?? '',
            city: data.city ?? '',
            province: data.province ?? '',
            postalCode: data.postalCode ?? ''
        };
        this.step = Math.min(Math.max(data.step || 1, 1), REVIEW);
        this.restored = true;
        this.remember();
        if (this.step === REVIEW) {
            this.openReview();
        }
        if (this.step > 1) {
            this.requireDocuments();
        }
    }

    // Screen 4 as it was saved: the US answer and the other countries.
    restoreForeign(data) {
        if (data.usPerson !== true && data.usPerson !== false) {
            return;
        }
        const rows = this.parsed(data.otherTaxJson, []);
        const us = rows.find((row) => row.country === US_ROW.country);
        const others = rows
            .filter((row) => row !== us)
            .map((row, i) => ({ id: `other${i}`, country: row.country, ...this.savedTax(row) }));
        this.us = { ...US_ROW, ...(us ? this.savedTax(us) : {}) };
        this.others = others.length ? others : [{ id: 'other0' }];
        this.nextId = this.others.length;
        this.answers = { ...this.answers, usPerson: data.usPerson ? 'Yes' : 'No', elsewhere: others.length ? 'Yes' : 'No' };
    }

    // An application without a document goes back to the screen that asks for it.
    async requireDocuments() {
        const generation = this.generation;
        try {
            const status = await documentStatus({ reference: this.reference, code: this.resumeCode });
            if (generation !== this.generation) {
                return;
            }
            const wanted = !status.hasId ? 1 : !status.hasAddress ? Math.min(this.step, 2) : this.step;
            if (wanted !== this.step) {
                this.step = wanted;
                this.editing = false;
            }
        } catch (e) {
            // Carry on where the application was.
        }
    }

    parsed(json, fallback) {
        try {
            return JSON.parse(json) || fallback;
        } catch (e) {
            return fallback;
        }
    }

    // A saved answer for one country: a confirmed masked number, or the reason there is none.
    savedTax(saved) {
        if (saved.taxNumber) {
            return { kept: saved.taxNumber };
        }
        return saved.noTinReason ? { skip: true, noTinReason: saved.noTinReason, explanation: saved.explanation } : {};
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
        this.editing = false;
        this.documents = {};
        this.photos = {};
        this.pdfNames = {};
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
        this.linkText = LINK_PROBLEM;
        this.linkFallback = false;
        this.photoBusy = false;
        this.startKey = '';
        this.alreadySubmitted = false;
        this.copyMessage = '';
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
        const { name, value } = event.target;
        this.form = { ...this.form, [name]: name === 'idNumber' ? value.replace(/\s/g, '') : value };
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

    get isReview() {
        return this.step === REVIEW;
    }

    get showBack() {
        return !this.editing;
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

    get step5Class() {
        return this.stepClass(REVIEW);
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
        if (this.editing) {
            return 'Save and back to review';
        }
        return ['Next: where you live', 'Next: South African tax', 'Next: foreign tax', 'Next: review'][this.step - 1];
    }

    // Each Next saves the screen. We only move on once the server has it.
    async goNext() {
        this.error = undefined;
        this.idError = undefined;
        if (this.busy || this.photoBusy || !this.formIsValid()) {
            return;
        }
        if (this.step === 1) {
            const keepId = !this.form.idNumber && this.maskedId;
            if (!keepId && !/^\d{13}$/.test(this.form.idNumber)) {
                this.idError = 'Please check your ID number. It should be 13 digits. For this demo, use a made-up number.';
                return;
            }
            if (!mobileLooksRight(this.form.mobile)) {
                this.idError = 'Please enter a South African mobile number, for example 082 555 0101.';
                return;
            }
            if (!this.template.querySelector('c-coinit-document').hasDocument) {
                this.error = 'Please add a photo of your ID document.';
                return;
            }
        }
        if (this.step === 2 && !this.template.querySelector('c-coinit-document').hasDocument) {
            this.error = 'Please add your proof of address.';
            return;
        }
        if (this.step === 3 || this.step === 4) {
            const pending = this.rowsFor(this.selected.filter((row) => (row.id === 'sa') === (this.step === 3)));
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
                await this.sendDocument(generation, 'Your address is saved, but your proof of address is not. Please add it and try again.');
            } else if (this.step === 3) {
                await saveSouthAfricanTax({
                    reference: this.reference,
                    code: this.resumeCode,
                    answerJson: JSON.stringify(this.taxAnswer(this.sa))
                });
            } else if (this.step === 4) {
                await saveForeignTax({
                    reference: this.reference,
                    code: this.resumeCode,
                    usPerson: this.usYes,
                    residenciesJson: JSON.stringify(this.residencies.slice(1))
                });
            }
            if (generation === this.generation) {
                this.photoBusy = false;
                this.step = this.editing ? REVIEW : this.step + 1;
                if (this.step === REVIEW) {
                    this.openReview();
                }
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
            // The marketing link may carry ?channel=Email; Apex keeps it only if it is one of the six known names.
            const channel = new URLSearchParams(window.location.search).get('channel');
            this.startKey = this.startKey || newStartKey();
            const started = await startApplication({ ...fields, channel, startKey: this.startKey });
            if (generation !== this.generation) {
                return;
            }
            this.reference = started.reference;
            this.resumeCode = started.resumeCode;
            this.startKey = '';
            this.remember();
        }
        if (this.form.idNumber) {
            this.maskedId = '*********' + this.form.idNumber.slice(-4);
        }
        // The application exists now, so a retry updates it and does not make another.
        await this.sendDocument(generation, 'Your details are saved, but your ID photo is not. Please add it and try again.');
    }

    // Sends the photo on this screen if the server does not have it yet. We only move on once it does.
    async sendDocument(generation, message) {
        if (generation !== this.generation) {
            return;
        }
        const photo = this.template.querySelector('c-coinit-document');
        if (!(await photo.upload(this.reference, this.resumeCode))) {
            throw { body: { message } };
        }
    }

    goBack() {
        if (this.locked) {
            return;
        }
        this.error = undefined;
        this.photoBusy = false;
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

    // Every country as it is saved and sent, South Africa first.
    get residencies() {
        return this.selected.map((row) => ({ country: row.country, ...this.taxAnswer(row) }));
    }

    // ----- review -----
    openReview() {
        this.editing = false;
        this.error = undefined;
        this.loadDocuments();
    }

    async loadDocuments() {
        const generation = this.generation;
        const request = ++this.statusRequest;
        this.documents = { loading: true };
        let documents;
        try {
            const status = await documentStatus({ reference: this.reference, code: this.resumeCode });
            documents = { ...status, loaded: true };
        } catch (e) {
            documents = { failed: true };
        }
        if (generation === this.generation && request === this.statusRequest) {
            this.documents = documents;
        }
    }

    handleUploaded(event) {
        const { reference, kind, url, pdfName } = event.detail;
        if (reference === this.reference) {
            this.photos = { ...this.photos, [kind]: url };
            this.pdfNames = { ...this.pdfNames, [kind]: pdfName };
        }
    }

    handleEdit(event) {
        if (this.locked) {
            return;
        }
        this.declared = false;
        this.error = undefined;
        this.idError = undefined;
        this.editing = true;
        this.step = Number(event.target.dataset.step);
    }

    get documentsFailed() {
        return Boolean(this.documents.failed);
    }

    get documentsReady() {
        return Boolean(this.documents.loaded && this.documents.hasId && this.documents.hasAddress);
    }

    get documentMissing() {
        return Boolean(this.documents.loaded && !this.documentsReady);
    }

    documentView(kind, label, has) {
        const { loading, failed } = this.documents;
        const saved = Boolean(this.documents[has]);
        const url = saved ? this.photos[kind] : undefined;
        let text = url ? 'Saved.' : NO_PREVIEW;
        if (loading) {
            text = 'Checking…';
        } else if (failed) {
            text = 'We could not check this document.';
        } else if (!saved) {
            text = 'Missing';
        }
        const pdfName = url ? this.pdfNames[kind] : undefined;
        return { label, url: pdfName ? undefined : url, pdfName, text, textClass: saved ? 'ok' : loading ? 'hint' : 'error' };
    }

    // A detail that comes from the document status, not from the page.
    fromDocuments(label, value) {
        if (this.documents.loading) {
            return item(label, 'Checking…');
        }
        return item(label, this.documents.failed ? 'Not checked' : value);
    }

    taxItems(row, label) {
        const answer = this.taxAnswer(row);
        if (answer.taxNumber) {
            return [item(label, `Tax number: ${maskTax(answer.taxNumber)}`)];
        }
        const items = [item(label, REASONS[answer.noTinReason] && `No tax number: ${REASONS[answer.noTinReason]}`)];
        if (answer.noTinReason === 'B') {
            items.push(item(`${label}: why`, answer.explanation));
        }
        return items;
    }

    get reviewSections() {
        if (!this.isReview) {
            return [];
        }
        const { form, address, documents } = this;
        const foreign = this.selected.filter((row) => row.id !== 'sa');
        return [
            {
                step: 1,
                title: 'About you',
                items: [
                    item('First name', form.firstName),
                    item('Last name', form.lastName),
                    item('ID number', this.maskedId),
                    item('Email', form.email),
                    item('Mobile number', form.mobile),
                    item('Account type', form.accountType),
                    item('Number is on WhatsApp', this.answers.isWhatsApp),
                    item('Permission to contact you on WhatsApp', this.waConsent ? 'Yes' : 'No')
                ],
                document: this.documentView('id', 'ID document', 'hasId')
            },
            {
                step: 2,
                title: 'Where you live',
                items: [
                    item('Street address', address.street),
                    item('Suburb', address.suburb),
                    item('City or town', address.city),
                    item('Province', address.province),
                    item('Postal code', address.postalCode),
                    this.fromDocuments('Proof of address type', documents.proofType),
                    this.fromDocuments('Date on the document', documents.proofDate),
                    this.fromDocuments('Address read from your document (simulated)', documents.readAddress)
                ],
                document: this.documentView('address', 'Proof of address', 'hasAddress')
            },
            { step: 3, title: 'South African tax', items: this.taxItems(this.sa, 'South Africa') },
            {
                step: 4,
                title: 'Foreign tax',
                items: [
                    item('US citizen or US tax resident', this.answers.usPerson),
                    item('Tax resident in any other country', this.answers.elsewhere),
                    ...foreign.flatMap((row) => this.taxItems(row, row.country))
                ]
            }
        ].map((section) => ({ ...section, editLabel: `Edit ${section.title}` }));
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
        // A number belongs to one country: a new country needs a new lookup.
        const stale = field === 'country' ? { kept: undefined, lookup: undefined, confirmed: undefined, consent: false } : {};
        this.updateRow(id, { ...stale, [field]: event.target.value });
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
        return this.busy ? 'Sending…' : 'Submit';
    }

    get submitDisabled() {
        return this.busy || !this.documentsReady;
    }

    async handleSubmit(event) {
        event.preventDefault();
        if (this.busy || this.step !== REVIEW) {
            return;
        }
        if (!this.documentsReady) {
            this.error = 'We need both your documents before you can submit.';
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
                residenciesJson: JSON.stringify(this.residencies),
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
}

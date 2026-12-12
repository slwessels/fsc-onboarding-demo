import { LightningElement, api } from 'lwc';
import uploadDocument from '@salesforce/apex/CoinitDocumentController.upload';
import documentStatus from '@salesforce/apex/CoinitDocumentController.status';

const IMAGE_TYPES = ['image/jpeg', 'image/png'];
const PDF_TYPE = 'application/pdf';
// A phone photo is a few megabytes; it is shrunk before it is sent.
const MAX_FILE_BYTES = 15000000;
// A PDF is sent as it is, so its own size is limited: 1.5 MB (the Apex heap). The same limit as CoinitDocumentController.
const MAX_PDF_BYTES = 1500000;
// The same limit as CoinitDocumentController.
const MAX_CHARS = 2000000;
const PROOF_TYPES = ['Bill', 'Bank statement', 'Lease'];

// A date as yyyy-mm-dd in the browser's own time.
function isoDay(date) {
    return new Date(date.getTime() - date.getTimezoneOffset() * 60000).toISOString().slice(0, 10);
}

/**
 * One document photo: the ID document (kind "id") or the proof of address (kind "address").
 * With a reference and code it sends a photo at once. Without them it holds it until the parent calls upload().
 */
export default class CoinitDocument extends LightningElement {
    @api kind = 'id';
    @api reference;
    @api code;
    /** Optional, kind "address": what the customer typed, as {street, suburb, city, province, postalCode}. */
    @api address;
    /** True while the page is saving something: the buttons and fields wait. */
    @api disabled = false;

    photo; // {url, fileName}: chosen on this device
    sent = false; // the server has this photo
    saved = false; // the server has a photo of this kind
    readAddress;
    proofType = '';
    proofDate = '';
    _working = false;
    error;
    failed = false; // the last try to send the photo on screen did not work
    checking;
    preparing; // a new photo is being shrunk and sent
    sending;
    sentAddress; // the typed address the simulated read was given

    // The page waits while a photo is shrunk or sent, so Back, Next and the fields cannot change under it.
    get working() {
        return this._working;
    }

    set working(value) {
        if (value !== this._working) {
            this._working = value;
            this.dispatchEvent(new CustomEvent('busychange', { detail: { busy: value } }));
        }
    }

    get locked() {
        return this.working || this.disabled;
    }

    disconnectedCallback() {
        // Removed from the page while busy: tell the page it no longer waits for this photo.
        if (this._working) {
            this.dispatchEvent(new CustomEvent('busychange', { detail: { busy: false } }));
        }
    }

    connectedCallback() {
        if (this.reference && this.code) {
            this.checking = this.check();
        }
    }

    async check() {
        try {
            const status = await documentStatus({ reference: this.reference, code: this.code });
            this.saved = this.saved || (this.isAddress ? status.hasAddress : status.hasId);
            this.readAddress = this.readAddress || (this.isAddress ? status.readAddress : undefined);
        } catch (e) {
            // Not knowing is treated as not saved.
        }
        this.checking = undefined;
    }

    /** True when there is a photo, held here or already saved. */
    @api
    get hasDocument() {
        return Boolean(this.photo || this.saved || this.checking);
    }

    /** Sends a held photo. Resolves true when this kind of document is saved, false when it is not. */
    @api
    async upload(reference, code) {
        await this.checking;
        // A re-take that is still being shrunk or sent finishes first, so the old photo is never what we move on with.
        await this.preparing;
        await this.sending;
        if (!this.photo || (this.sent && this.sentAddress === this.addressJson)) {
            return this.saved;
        }
        return this.send(reference, code);
    }

    send(reference, code) {
        const missing = this.missingDetails;
        if (missing) {
            this.error = missing;
            return Promise.resolve(false);
        }
        this.sending = this.sendPhoto(reference, code);
        return this.sending;
    }

    get addressJson() {
        return this.isAddress && this.address ? JSON.stringify(this.address) : null;
    }

    async sendPhoto(reference, code) {
        this.working = true;
        this.error = undefined;
        this.failed = false;
        const addressJson = this.addressJson;
        const held = this.photo;
        const { url, fileName } = held;
        try {
            const result = await uploadDocument({
                reference,
                code,
                docType: this.isAddress ? 'Proof of address' : 'ID document',
                fileName,
                base64: url.split(',')[1],
                proofType: this.isAddress ? this.proofType : null,
                documentDate: this.isAddress ? this.proofDate : null,
                addressJson
            });
            if (this.photo !== held) {
                // A newer photo was chosen while this one was on its way: its own send decides what is saved.
                return false;
            }
            this.sentAddress = addressJson;
            this.sent = true;
            this.saved = true;
            this.readAddress = result.readAddress;
            // The page keeps this copy to show on the review: photos are never fetched back.
            this.dispatchEvent(new CustomEvent('uploaded', { detail: { reference, kind: this.isAddress ? 'address' : 'id', url, pdfName: this.isPdf ? fileName : undefined } }));
            return true;
        } catch (e) {
            if (this.photo === held) {
                // The photo is kept so that it can be tried again.
                this.failed = true;
                this.error = e.body?.message ?? 'The upload did not work. Please try again.';
            }
            return false;
        } finally {
            this.working = false;
        }
    }

    get missingDetails() {
        if (!this.isAddress) {
            return undefined;
        }
        if (!this.proofType) {
            return 'Please choose bill, bank statement or lease.';
        }
        if (!this.proofDate || this.proofDate < this.minDate || this.proofDate > this.maxDate) {
            return 'Please enter the date on the document. It must be within the last 3 months.';
        }
        return undefined;
    }

    handleFile(event) {
        const input = event.target;
        const file = input.files && input.files[0];
        input.value = '';
        if (!file || this.locked) {
            return Promise.resolve();
        }
        this.error = undefined;
        const pdf = file.type === PDF_TYPE;
        if (!pdf && !IMAGE_TYPES.includes(file.type)) {
            this.error = 'Please choose a JPG or PNG photo, or a PDF.';
            return Promise.resolve();
        }
        if (pdf ? file.size > MAX_PDF_BYTES : file.size > MAX_FILE_BYTES) {
            this.error = pdf ? 'That PDF is too large. A PDF can be up to 1.5 MB. Please use a smaller PDF or a photo.' : 'That photo is too large. Please take a smaller one.';
            return Promise.resolve();
        }
        this.preparing = this.prepare(file);
        return this.preparing;
    }

    // Shrinks a new photo and, if there is an application, sends it. Next waits for all of it.
    async prepare(file) {
        this.working = true;
        let url;
        try {
            url = file.type === PDF_TYPE ? await this.readRaw(file) : await this.shrink(file);
        } catch (e) {
            this.error = 'We could not read that photo.';
        }
        if (!url) {
            this.working = false;
            return;
        }
        if (file.type !== PDF_TYPE && url.length > MAX_CHARS) {
            this.working = false;
            this.error = 'That photo is too large. Please take a smaller one.';
            return;
        }
        this.photo = { url, fileName: file.name, isPdf: file.type === PDF_TYPE };
        this.sent = false;
        this.failed = false;
        this.readAddress = undefined;
        if (this.reference && this.code) {
            await this.send(this.reference, this.code);
        }
        this.working = false;
    }

    // A PDF is not shrunk or previewed: the file is sent as it is, as a data URL (the text after the comma is its base64).
    readRaw(file) {
        return new Promise((resolve, reject) => {
            const reader = new FileReader();
            reader.onload = () => resolve(String(reader.result));
            reader.onerror = () => reject(reader.error);
            reader.readAsDataURL(file);
        });
    }

    // Resize to at most 1600 pixels and save as a JPEG so a phone photo uploads quickly.
    async shrink(file) {
        const bitmap = await createImageBitmap(file, { imageOrientation: 'from-image' });
        const scale = Math.min(1, 1600 / Math.max(bitmap.width, bitmap.height));
        const canvas = document.createElement('canvas');
        canvas.width = Math.round(bitmap.width * scale);
        canvas.height = Math.round(bitmap.height * scale);
        const context = canvas.getContext('2d');
        context.fillStyle = '#fff';
        context.fillRect(0, 0, canvas.width, canvas.height);
        context.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
        return canvas.toDataURL('image/jpeg', 0.82);
    }

    // A change of type or date applies to the photo on screen, so it is sent again.
    handleProof(event) {
        this[event.target.dataset.field] = event.target.value;
        this.error = undefined;
        if (this.photo) {
            this.sent = false;
            if (this.reference && this.code) {
                this.send(this.reference, this.code);
            }
        }
    }

    handleRetry() {
        this.send(this.reference, this.code);
    }

    // Drop a new photo that did not upload and keep the one already saved.
    handleKeep() {
        this.photo = undefined;
        this.error = undefined;
    }

    // The type and date are saved with the photo, so on their own they change nothing.
    get needsPhotoAgain() {
        return Boolean(this.saved && !this.photo && (this.proofType || this.proofDate));
    }

    get isAddress() {
        return this.kind === 'address';
    }

    get title() {
        return this.isAddress ? 'Proof of address' : 'Photo of your ID document';
    }

    get help() {
        return this.isAddress
            ? 'A bill, bank statement or lease with your address, dated within the last 3 months. A photo (JPG or PNG) or a PDF up to 1.5 MB.'
            : 'Your ID card, smart card or passport photo page. Use a clear, flat photo in good light. A photo (JPG or PNG) or a PDF up to 1.5 MB.';
    }

    get proofOptions() {
        return PROOF_TYPES.map((value) => ({ value, checked: value === this.proofType }));
    }

    get maxDate() {
        return isoDay(new Date());
    }

    get minDate() {
        const date = new Date();
        const day = date.getDate();
        date.setMonth(date.getMonth() - 3);
        // 31 May less three months is the end of February, as in Apex addMonths.
        if (date.getDate() !== day) {
            date.setDate(0);
        }
        return isoDay(date);
    }

    get status() {
        if (this.photo) {
            return this.sent ? 'Saved.' : this.failed ? 'This new photo did not upload, so it is not saved.' : 'Not saved yet.';
        }
        return this.saved ? `Your ${this.isAddress ? 'proof of address' : 'ID photo'} is saved.` : '';
    }

    get statusClass() {
        if (this.photo && !this.sent) {
            return this.failed ? 'error' : 'hint';
        }
        return 'ok';
    }

    get isPdf() {
        return Boolean(this.photo && this.photo.isPdf);
    }

    get hasPhoto() {
        return Boolean(this.photo || this.saved);
    }

    get takeLabel() {
        return this.hasPhoto ? 'Re-take photo' : 'Take a photo';
    }

    get fileLabel() {
        return this.hasPhoto ? 'Choose another file' : 'Choose a file';
    }

    get canRetry() {
        return Boolean(this.photo && !this.sent && !this.working && this.reference && this.code);
    }

    get canKeep() {
        return this.canRetry && this.saved;
    }

    get isHeld() {
        return Boolean(this.photo && !this.reference);
    }

    get showRead() {
        return Boolean(this.readAddress && (this.sent || !this.photo));
    }
}

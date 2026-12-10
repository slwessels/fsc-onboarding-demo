import { LightningElement, api } from 'lwc';
import basePath from '@salesforce/community/basePath';

export default class CoinitNav extends LightningElement {
    @api bankName = 'CoinIT';
    @api openAccountPath = '/open-account';
    @api investPath = '/invest';
    @api loginPath = '/login';

    menuOpen = false;
    scrolled = false;
    path = '';

    connectedCallback() {
        this.path = window.location.pathname;
        this._onScroll = () => {
            this.scrolled = window.scrollY > 8;
        };
        this._onKey = (event) => {
            if (event.key === 'Escape') {
                this.menuOpen = false;
            }
        };
        window.addEventListener('scroll', this._onScroll, { passive: true });
        window.addEventListener('keydown', this._onKey);
    }

    disconnectedCallback() {
        window.removeEventListener('scroll', this._onScroll);
        window.removeEventListener('keydown', this._onKey);
    }

    get homeUrl() {
        return basePath + '/';
    }

    get openUrl() {
        return basePath + this.openAccountPath;
    }

    get investUrl() {
        return basePath + this.investPath;
    }

    get loginUrl() {
        return basePath + this.loginPath;
    }

    get isInvest() {
        return this.path.startsWith(this.investUrl);
    }

    get isHome() {
        const p = this.path.replace(/\/$/, '');
        return p === basePath || p === '';
    }

    get homeClass() {
        return this.isHome ? 'link current' : 'link';
    }

    get investClass() {
        return this.isInvest ? 'link current' : 'link';
    }

    get homeCurrent() {
        return this.isHome ? 'page' : null;
    }

    get investCurrent() {
        return this.isInvest ? 'page' : null;
    }

    get headerClass() {
        return this.scrolled ? 'head scrolled' : 'head';
    }

    get panelClass() {
        return this.menuOpen ? 'panel open' : 'panel';
    }

    get menuExpanded() {
        return this.menuOpen ? 'true' : 'false';
    }

    toggleMenu() {
        this.menuOpen = !this.menuOpen;
    }

    closeMenu() {
        this.menuOpen = false;
    }
}

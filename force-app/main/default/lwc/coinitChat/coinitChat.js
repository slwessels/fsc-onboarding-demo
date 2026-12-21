import { LightningElement } from 'lwc';
import isGuest from '@salesforce/user/isGuest';

// Picks the chat for this visitor: onboarding when signed out, investment when signed in.
// The chat code itself is loaded by the site's head markup (it cannot run inside a component),
// so this component only sends it a message.
export default class CoinitChat extends LightningElement {
    connectedCallback() {
        document.dispatchEvent(
            new CustomEvent('coinit-chat-start', { detail: isGuest ? 'onboarding' : 'investment' })
        );
    }
}

import { LightningElement, api, wire } from 'lwc';
import getSecurityWarning from '@salesforce/apex/nksGetSecurityWarning.getSecurityWarning';

export default class NksSecurityWarning extends LightningElement {
    @api recordId;
    @api relationshipField;
    @api objectApiName;

    isExpanded = false;
    showWarning = false;
    warningText = '';

    renderedCallback() {
        this.template.host.classList.toggle('is-hidden', !this.showWarning);
    }

    get isCollapsed() {
        return !this.isExpanded;
    }

    get iconName() {
        return this.isExpanded ? 'utility:chevronup' : 'utility:chevrondown';
    }

    handleToggle() {
        this.isExpanded = !this.isExpanded;
    }
    @wire(getSecurityWarning, {
        recordId: '$recordId',
        relationshipField: '$relationshipField',
        objectApiName: '$objectApiName'
    })
    handleSecurityWarning({ data }) {
        if (data !== undefined) {
            this.showWarning = true;
            this.warningText = data;
        } else {
            this.showWarning = false;
            this.warningText = '';
        }
    }
}

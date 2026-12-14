import { LightningElement, api, track, wire } from 'lwc';
import { getFieldValue, getFieldDisplayValue, getRecord } from 'lightning/uiRecordApi';
import { resolve } from 'c/nksComponentsUtils';

import PERSON_ACTORID_FIELD from '@salesforce/schema/Person__c.INT_ActorId__c';
import PERSON_FIRST_NAME from '@salesforce/schema/Person__c.INT_FirstName__c';
import PERSON_IDENT_FIELD from '@salesforce/schema/Person__c.Name';
import GENDER_FIELD from '@salesforce/schema/Person__c.INT_Sex__c';
import IS_DECEASED_FIELD from '@salesforce/schema/Person__c.INT_IsDeceased__c';
import FULL_NAME_FIELD from '@salesforce/schema/Person__c.NKS_Full_Name__c';
import AGE_FIELD from '@salesforce/schema/Person__c.CRM_Age__c';
import CITIZENSHIP_FIELD from '@salesforce/schema/Person__c.INT_Citizenships__c';
import MARITAL_STATUS_FIELD from '@salesforce/schema/Person__c.INT_MaritalStatus__c';
import WRITTEN_STANDARD_FIELD from '@salesforce/schema/Person__c.INT_KrrWrittenStandard__c';
import LEGAL_STATUS_FIELD from '@salesforce/schema/Person__c.INT_LegalStatus__c';
import NAV_ICONS from '@salesforce/resourceUrl/NKS_navIcons';

import getPersonBadges from '@salesforce/apex/NKS_BadgesController.getPersonBadges';
import getFullmaktBadges from '@salesforce/apex/NKS_BadgesController.getFullmaktBadges';
import getArbeidssoekerBadges from '@salesforce/apex/NKS_BadgesController.getArbeidssoekerBadges';
import getCaseBadges from '@salesforce/apex/NKS_BadgesController.getCaseBadges';
import getRelatedRecord from '@salesforce/apex/NksRecordInfoController.getRelatedRecord';
import getVeilederName from '@salesforce/apex/NKS_NOMController.getEmployeeName';
import getVeilederIdent from '@salesforce/apex/NKS_AktivitetsplanController.getOppfolgingsInfo';
import getKrrInformation from '@salesforce/apex/NKS_KrrInformationController.getKrrInformation';
import { adaptBadgeResult } from 'c/nksBadgeDtoAdapter';

const PERSON_FIELDS = [
    PERSON_FIRST_NAME,
    PERSON_IDENT_FIELD,
    PERSON_ACTORID_FIELD,
    GENDER_FIELD,
    IS_DECEASED_FIELD,
    FULL_NAME_FIELD,
    AGE_FIELD,
    CITIZENSHIP_FIELD,
    MARITAL_STATUS_FIELD,
    WRITTEN_STANDARD_FIELD,
    LEGAL_STATUS_FIELD
];

export default class NksPersonHighlightPanel extends LightningElement {
    @api recordId;
    @api objectApiName;
    @api relationshipField;

    @track loadingStates = {
        getPersonBadges: true,
        getFullmaktBadges: true,
        getRecordPerson: true
    };

    shownBadge;
    personId;
    actorId;
    veilederName;
    veilederIdent;
    fullName;
    firstName;
    personIdent;
    badges;
    dateOfDeath;
    badgeContent;
    errorMessageList = {};
    errorMessages;
    erNasjonalOppfolging = false;
    oppfolgingAndMeldekortData = {};
    personDetails;
    uuAlertText = '';
    badgeSources = { person: [], fullmakt: [], arbeidssoeker: [], case: [] };

    connectedCallback() {
        // Listen for global uncaught errors in case component crashes during lifecycle to try to find out why header sometimes does not render
        window.addEventListener('error', (event) => {
            console.error('Uncaught error in NksPersonHighlightPanel:', event.error);
        });
    }

    errorCallback(error, stack) {
        console.error('Error caught by errorCallback in parent nksPersonHighlightPanel: ', error, stack);
    }

    @wire(getVeilederIdent, { actorId: '$actorId' })
    wireVeilIdentInfo({ data, error }) {
        if (data) {
            this.veilederIdent = data.primaerVeileder;
            this.underOppfolging = data.underOppfolging;
            this.oppfolgingAndMeldekortData.underOppfolging = this.underOppfolging;
            this.oppfolgingAndMeldekortData.veilederIdent = this.veilederIdent;

            // When wiredPersonInfo runs, it instantly sends oppfolgingAndMeldekortData to the mid component
            // and does not resend it when this dependant wire has finished running, therefore the code below
            // is needed to send oppfolging and veilederident afterwards.
            const midPanel = this.template.querySelector('c-nks-person-highlight-panel-mid');
            if (midPanel) {
                midPanel.updateOppfolging(this.oppfolgingAndMeldekortData);
            }
            if (data.underOppfolging && data.OppfolgingsEnhet.enhetId === '4154') {
                this.erNasjonalOppfolging = true;
                this.setWiredBadge();
            }
        } else if (error) {
            this.addErrorMessage('getVeilederIdent', error);
            console.error(error);
        }
    }

    @wire(getVeilederName, { navIdent: '$veilederIdent' })
    wiredName({ data, error }) {
        if (data) {
            this.veilederName = data;
            this.oppfolgingAndMeldekortData.veilederName = this.veilederName;
        } else if (error) {
            console.error('Error occurred: ', JSON.stringify(error, null, 2));
        }
    }

    @wire(getPersonBadges, { personId: '$personId' })
    wiredPersonBadges(result) {
        if (this.handleBadgeSource('person', result)) {
            this.loadingStates.getPersonBadges = false;
        }
    }

    @wire(getFullmaktBadges, { personId: '$personId' })
    wiredFullmaktBadges(result) {
        if (this.handleBadgeSource('fullmakt', result)) {
            this.loadingStates.getFullmaktBadges = false;
        }
    }

    @wire(getArbeidssoekerBadges, { personIdent: '$personIdent' })
    wiredArbeidssoekerBadges(result) {
        this.handleBadgeSource('arbeidssoeker', result);
    }

    @wire(getCaseBadges, { caseId: '$caseId' })
    wiredCaseBadges(result) {
        this.handleBadgeSource('case', result);
    }

    get caseId() {
        return this.objectApiName === 'Case' ? this.recordId : undefined;
    }

    handleBadgeSource(source, { data, error }) {
        const complete = Boolean(error) || data !== undefined;
        if (!complete) {
            return false;
        }
        if (error) {
            this.badgeSources = { ...this.badgeSources, [source]: [] };
            this.addErrorMessage(`badge_${source}`, error);
            console.error(`Error loading ${source} badges:`, error);
        } else if (data !== undefined) {
            try {
                const result = adaptBadgeResult(source, data);
                this.badgeSources = { ...this.badgeSources, [source]: result.badges };
                if (result.errors.length) {
                    this.addErrorMessage(`badge_${source}`, result.errors);
                }
            } catch (adapterError) {
                this.badgeSources = { ...this.badgeSources, [source]: [] };
                this.addErrorMessage(`badge_${source}`, adapterError.message);
                console.error(`Invalid ${source} badge response:`, adapterError);
            }
        }
        this.setWiredBadge();
        return true;
    }

    setWiredBadge() {
        const personBadges = this.badgeSources.person;
        const accessNames = ['isNavEmployee', 'isConfidential'];
        this.personAccessBadges = personBadges.filter((badge) => accessNames.includes(badge.name));
        this.isNavEmployee = this.personAccessBadges.some((badge) => badge.name === 'isNavEmployee');
        this.isConfidential = this.personAccessBadges.some((badge) => badge.name === 'isConfidential');

        const badges = [
            ...(this.erNasjonalOppfolging
                ? [
                      {
                          name: 'NOE',
                          label: 'NOE',
                          styling: 'slds-theme_warning slds-m-left_x-small slds-m-vertical_xx-small pointer slds-badge',
                          clickable: true,
                          tabindex: '0',
                          badgeContent: 'NOE',
                          badgeContentType: 'NOE'
                      }
                  ]
                : []),
            ...personBadges.filter((badge) => !accessNames.includes(badge.name)),
            ...this.badgeSources.fullmakt,
            ...this.badgeSources.case,
            ...(this.isArbeidssoeker
                ? [
                      {
                          name: 'arbeidssoeker',
                          label: 'Arbeidssøker',
                          styling: 'slds-theme_warning slds-m-left_x-small slds-badge',
                          clickable: false
                      }
                  ]
                : [])
        ];
        const order = [
            'NOE',
            'securityMeasures',
            'isDeceased',
            'powerOfAttorney',
            'guardianshipOrFuturePowerOfAttorney',
            'spokenLanguageInterpreter',
            'degreeOfHearingAndVisualImpairment',
            'krr',
            'openSTO',
            'arbeidssoeker',
            'historicalGuardianship'
        ];
        this.badges = badges.sort((left, right) => order.indexOf(left.name) - order.indexOf(right.name));
        this.dateOfDeath = this.badges.find((badge) => badge.name === 'isDeceased')?.badgeContent?.[0]?.dateOfDeath;
        this.setUuAlertText();
    }

    @wire(getRecord, {
        recordId: '$personId',
        fields: PERSON_FIELDS
    })
    wiredPersonInfo({ error, data }) {
        this.loadingStates.getRecordPerson = !(error || data);
        if (data) {
            this.actorId = getFieldValue(data, PERSON_ACTORID_FIELD);
            this.fullName = getFieldValue(data, FULL_NAME_FIELD);
            this.firstName = getFieldValue(data, PERSON_FIRST_NAME);
            this.personIdent = getFieldValue(data, PERSON_IDENT_FIELD);
            this.personDetails = {
                personId: this.personId,
                firstName: this.firstName,
                personIdent: this.personIdent,
                actorId: this.actorId,
                fullName: this.fullName,
                gender: getFieldValue(data, GENDER_FIELD),
                isDeceased: getFieldValue(data, IS_DECEASED_FIELD),
                age: getFieldValue(data, AGE_FIELD),
                writtenStandard: getFieldValue(data, WRITTEN_STANDARD_FIELD),
                citizenship: this.capitalizeFirstLetter(getFieldValue(data, CITIZENSHIP_FIELD)),
                maritalStatus: this.capitalizeFirstLetter(
                    this.formatMaritalStatus(
                        getFieldValue(data, MARITAL_STATUS_FIELD),
                        getFieldValue(data, GENDER_FIELD)
                    )
                ),
                legalStatus: getFieldDisplayValue(data, LEGAL_STATUS_FIELD)
            };

            this.oppfolgingAndMeldekortData.actorId = this.actorId;
            this.oppfolgingAndMeldekortData.firstName = this.firstName;
            this.oppfolgingAndMeldekortData.name = this.personIdent;

            this.loadKrrData();
            this.handleBackgroundColor();
        } else if (error) {
            if (error.status !== 404) {
                this.addErrorMessage('getRecord', error);
            }
            console.error(error);
            this.handleBackgroundColor();
        }
    }

    @wire(getRecord, {
        recordId: '$recordId',
        fields: '$wireFields'
    })
    wiredRecordInfo({ error, data }) {
        if (data) {
            if (this.relationshipField && this.objectApiName) {
                this.getRelatedRecordId(this.relationshipField, this.objectApiName);
            }
        }
        if (error) {
            this.addErrorMessage('wiredRecordInfo', error);
            console.error(error);
        }
    }

    // Override field value with fresh data from KRR and keep the field value as fallback if KRR call fails
    async loadKrrData() {
        try {
            const result = await getKrrInformation({ personIdent: this.personIdent });
            if (result?.language) {
                this.personDetails.writtenStandard = result.language;
            }
        } catch (error) {
            console.error('Error loading KRR data:', error);
        }
    }

    onKeyPressHandler(event) {
        if (event.key === 'Enter' || event.key === ' ') {
            this.onClickHandler(event);
        }
    }

    onClickHandler(event) {
        const selectedBadge = event.target.dataset.id;
        const cmp = this.template.querySelector(
            `lightning-layout-item[data-id="${selectedBadge}"] c-nks-person-highlight-panel-badge-content`
        );
        if (cmp == null) return;
        this.handleSelectedBadge(cmp.dataset.id, selectedBadge);
    }

    handleSelectedBadge(selectedBadge, badge) {
        if (this.shownBadge === selectedBadge) {
            this.closeBadge();
            return;
        }
        this.shownBadge = selectedBadge;
        this.setExpanded(badge);
    }

    closeBadge() {
        this.shownBadge = '';
        this.setExpanded(null);
    }

    setExpanded(selectedBadge) {
        const badges = this.template.querySelectorAll('.slds-badge');
        badges.forEach((badge) => {
            if (badge instanceof HTMLElement && badge.dataset.id === selectedBadge && badge.ariaExpanded === 'false') {
                // eslint-disable-next-line @locker/locker/distorted-element-set-attribute
                badge.setAttribute('aria-expanded', 'true');
            } else if (badge.role === 'button') {
                // eslint-disable-next-line @locker/locker/distorted-element-set-attribute
                badge.setAttribute('aria-expanded', 'false');
            }
        });
    }

    getRelatedRecordId(relationshipField, objectApiName) {
        getRelatedRecord({
            parentId: this.recordId,
            relationshipField: relationshipField,
            objectApiName: objectApiName
        })
            .then((record) => {
                this.personId = resolve(relationshipField, record);
                this.oppfolgingAndMeldekortData.personId = this.personId;
            })
            .catch((error) => {
                this.addErrorMessage('getRelatedRecord', error);
                console.error(error);
            });
    }

    handleBackgroundColor() {
        const genderWrapper = this.template.querySelector('.gender-wrapper');
        if (!genderWrapper) return;
        const className = !this.personDetails?.fullName
            ? 'confidentialBackground'
            : this.personDetails?.isDeceased
            ? 'deadBackground'
            : this.personDetails?.gender === 'Kvinne'
            ? 'femaleBackground'
            : this.personDetails?.gender === 'Mann'
            ? 'maleBackground'
            : 'unknownBackground';
        genderWrapper.className = 'gender-wrapper ' + className;
    }

    capitalizeFirstLetter(str) {
        if (!str || typeof str !== 'string') {
            return '';
        }
        return str.charAt(0).toUpperCase() + str.slice(1).toLowerCase();
    }

    formatMaritalStatus(status, gender) {
        if (typeof status !== 'string') {
            return status;
        }

        if (status === 'ENKE_ELLER_ENKEMANN') {
            if (gender === 'Kvinne') return 'enke';
            if (gender === 'Mann') return 'enkemann';
            return 'enke/-mann';
        }

        return status.replace(/_/g, ' ');
    }

    setUuAlertText() {
        const securityMeasures = this.badges?.find((badge) => badge.badgeContentType === 'SecurityMeasure');
        const hasSecurityMeasures = securityMeasures?.badgeContent.length > 0;
        if (!(hasSecurityMeasures || this.isConfidential || this.isNavEmployee)) {
            this.uuAlertText = '';
            return;
        }

        const navEmployeeText = ' er egen ansatt';
        const isConfidentialText = ' skjermet';
        let alertText = `Bruker${this.isNavEmployee ? navEmployeeText : ''}`;
        const securityMeasureText = hasSecurityMeasures
            ? ` har ${securityMeasures?.label}: ${securityMeasures?.badgeContent
                  .map((secMeasure) => secMeasure.SecurityMeasure)
                  .join(', ')}`
            : '';
        const confidentialityText =
            this.isNavEmployee && this.isConfidential ? ', og' : this.isConfidential ? ' er' : '';
        alertText += confidentialityText;
        alertText += this.isConfidential ? isConfidentialText : '';
        alertText += (this.isNavEmployee || this.isConfidential) && hasSecurityMeasures ? ' og' : '';
        alertText += securityMeasureText || '';
        alertText += '.';
        this.uuAlertText = alertText;
    }

    addErrorMessage(errorName, error) {
        if (Array.isArray(error)) {
            this.errorMessageList[errorName] = error.flat();
        } else if (typeof error === 'object') {
            this.errorMessageList[errorName] = error.body?.exceptionType + ': ' + error.body?.message;
        } else {
            this.errorMessageList[errorName] = error;
        }
        this.updateErrorMessages();
    }

    closeErrorMessage(event) {
        const errorName = event.currentTarget.dataset.errorName;
        this.closeErrorMessages(errorName);
    }

    closeErrorMessages(errorName) {
        if (Object.keys(this.errorMessageList).includes(errorName)) {
            delete this.errorMessageList[errorName];
            this.updateErrorMessages();
        }
    }

    updateErrorMessages() {
        this.errorMessages = Object.keys(this.errorMessageList).map((errorName) => {
            return { errorName: errorName, error: this.errorMessageList[errorName] };
        });
    }

    get isLoading() {
        // eslint-disable-next-line @salesforce/aura/ecma-intrinsics, compat/compat
        return Object.values(this.loadingStates).some((isLoading) => isLoading);
    }

    get panelClass() {
        return this.fullName ? 'highlightPanel' : 'highlightPanelConfidential';
    }

    get isArbeidssoeker() {
        return this.badgeSources.arbeidssoeker.some((badge) => badge.name === 'arbeidssoeker');
    }

    get warningIconSrc() {
        return NAV_ICONS + '/warningTriangle.svg#warningTriangle';
    }

    get xMarkIconSrc() {
        return NAV_ICONS + '/xMarkIcon.svg#xMarkIcon';
    }

    get wireFields() {
        return this.objectApiName ? [`${this.objectApiName}.Id`] : [];
    }
}

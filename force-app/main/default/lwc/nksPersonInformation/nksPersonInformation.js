import { LightningElement, api, wire } from 'lwc';
import { getFieldValue, getRecord } from 'lightning/uiRecordApi';
import { NavigationMixin } from 'lightning/navigation';

import FULL_NAME_FIELD from '@salesforce/schema/MessagingSession.MessagingEndUser.Account.CRM_Person__r.CRM_FullName__c';
import PERSON_FIRST_NAME_FIELD from '@salesforce/schema/MessagingSession.MessagingEndUser.Account.CRM_Person__r.INT_FirstName__c';
import PERSON_ID_FIELD from '@salesforce/schema/MessagingSession.MessagingEndUser.Account.CRM_Person__r.Id';
import PERSON_IDENT_FIELD from '@salesforce/schema/MessagingSession.MessagingEndUser.Account.CRM_Person__r.Name';
import PERSON_ACTORID_FIELD from '@salesforce/schema/MessagingSession.MessagingEndUser.Account.CRM_Person__r.INT_ActorId__c';
import GENDER_FIELD from '@salesforce/schema/MessagingSession.MessagingEndUser.Account.CRM_Person__r.INT_Sex__c';
import AGE_FIELD from '@salesforce/schema/MessagingSession.MessagingEndUser.Account.CRM_Person__r.CRM_Age__c';
import CITIZENSHIP_FIELD from '@salesforce/schema/MessagingSession.MessagingEndUser.Account.CRM_Person__r.INT_Citizenships__c';
import MARITAL_STATUS_FIELD from '@salesforce/schema/MessagingSession.MessagingEndUser.Account.CRM_Person__r.INT_MaritalStatus__c';
import WRITTEN_STANDARD_FIELD from '@salesforce/schema/MessagingSession.MessagingEndUser.Account.CRM_Person__r.INT_KrrWrittenStandard__c';

import NAV_ICONS from '@salesforce/resourceUrl/NKS_navIcons';

import getPersonBadges from '@salesforce/apex/NKS_BadgesController.getPersonBadges';
import getFullmaktBadges from '@salesforce/apex/NKS_BadgesController.getFullmaktBadges';
import getArbeidssoekerBadges from '@salesforce/apex/NKS_BadgesController.getArbeidssoekerBadges';
import getVeilederName from '@salesforce/apex/NKS_NOMController.getEmployeeName';
import getVeilederIdent from '@salesforce/apex/NKS_AktivitetsplanController.getOppfolgingsInfo';
import getNavUnit from '@salesforce/apex/NKS_NavUnitSingleController.findUnit';
import getNavLinks from '@salesforce/apex/NKS_NavUnitLinks.getNavLinks';
import getKrrInformation from '@salesforce/apex/NKS_KrrInformationController.getKrrInformation';
import { adaptBadgeResult } from 'c/nksBadgeDtoAdapter';

const GENDER_ICONS = {
    Mann: 'MaleCircleFilled',
    Kvinne: 'FemaleCircleFilled',
    Ukjent: 'UnknownCircleFilled',
    default: 'confidentialCircleFilled'
};

const LANGUAGE_MAPPING = {
    nb: 'Bokmål',
    nn: 'Nynorsk'
};

export default class NksPersonInformation extends NavigationMixin(LightningElement) {
    @api recordId;
    @api objectApiName;
    @api showPersonBadges = false;
    @api leftAlignBadges = false;

    actorId;
    personIdent;
    personId;
    veilederIdent;
    fullName;
    firstName;
    gender;
    age;
    citizenship;
    maritalStatus;
    navUnit;
    formattedUnitLink;
    writtenStandard;
    veilederName;
    dateOfDeath;

    shownBadge;
    wiredBadge;
    badges;
    badgeSources = { person: [], fullmakt: [], arbeidssoeker: [] };

    erNasjonalOppfolging = false;
    uuAlertText = '';

    get personCrmField() {
        return 'MessagingEndUser.Account.CRM_Person__c';
    }

    get formattedFullName() {
        if (!this.fullName) return '';

        return this.fullName
            .toLowerCase()
            .split(' ')
            .map((word) => this.capitalizeFirstLetter(word))
            .join(' ');
    }

    get genderIcon() {
        if (!this.fullName) return GENDER_ICONS.default;
        return GENDER_ICONS[this.gender] || GENDER_ICONS.default;
    }

    get genderText() {
        if (this.gender === 'Ukjent') return 'Ukjent kjønn';
        return this.gender;
    }

    get genderIconSrc() {
        return NAV_ICONS + '/' + this.genderIcon + '.svg#' + this.genderIcon;
    }

    get formattedUnit() {
        return this.navUnit ? `${this.navUnit.enhetNr} ${this.navUnit.navn}` : '';
    }

    get formattedVeileder() {
        if (!this.veilederName || this.erNasjonalOppfolging) {
            return undefined;
        }
        let veilederInfo = 'Veileder: ' + this.veilederName;
        if (this.veilederIdent) {
            veilederInfo += ' (' + this.veilederIdent + ')';
        }
        return veilederInfo;
    }

    get formattedPersonInfo() {
        return [this.age, this.citizenship, this.maritalStatus].filter((x) => x != null).join(' / ');
    }

    get formattedWrittenStandard() {
        if (!this.writtenStandard) return null;

        const standard = LANGUAGE_MAPPING[this.writtenStandard.toLowerCase()];
        return standard ? `Målform: ${standard}` : null;
    }

    get badgeClass() {
        return (this.leftAlignBadges ? '' : 'slds-grow ') + 'slds-var-p-right_small';
    }

    get isArbeidssoeker() {
        return this.badgeSources.arbeidssoeker.some((badge) => badge.name === 'arbeidssoeker');
    }

    get links() {
        return [
            {
                id: 'aktivitetsplan',
                name: 'Aktivitetsplan',
                onclick: this.viewOppfolging
            },
            { id: 'meldekort', name: 'Meldekort', onclick: this.viewMeldekort }
        ];
    }

    get personIdentNotNull() {
        return this.personIdent != null && this.personIdent !== '';
    }

    async getVeilederIdent() {
        try {
            const result = await getVeilederIdent({ actorId: this.actorId });
            if (result) {
                this.veilederIdent = result.primaerVeileder;
                this.underOppfolging = result.underOppfolging;

                if (result.underOppfolging && result.OppfolgingsEnhet.enhetId === '4154') {
                    this.erNasjonalOppfolging = true;
                    this.setWiredBadge();
                    this.setWiredBadge();
                }
            }
        } catch (error) {
            console.error(error);
        }
    }

    async getVeilederName() {
        try {
            const result = await getVeilederName({ navIdent: this.veilederIdent });
            if (result) {
                this.veilederName = result;
            }
        } catch (error) {
            console.error(error);
        }
    }

    @wire(getRecord, {
        recordId: '$recordId',
        fields: [
            FULL_NAME_FIELD,
            PERSON_FIRST_NAME_FIELD,
            PERSON_ID_FIELD,
            PERSON_IDENT_FIELD,
            PERSON_ACTORID_FIELD,
            GENDER_FIELD,
            AGE_FIELD,
            CITIZENSHIP_FIELD,
            MARITAL_STATUS_FIELD,
            WRITTEN_STANDARD_FIELD
        ]
    })
    wiredRecordInfo({ error, data }) {
        if (data) {
            const oldPersonIdent = this.personIdent;
            this.fullName = getFieldValue(data, FULL_NAME_FIELD);
            this.personIdent = getFieldValue(data, PERSON_IDENT_FIELD);
            this.actorId = getFieldValue(data, PERSON_ACTORID_FIELD);
            this.gender = getFieldValue(data, GENDER_FIELD);
            this.age = getFieldValue(data, AGE_FIELD);
            this.firstName = getFieldValue(data, PERSON_FIRST_NAME_FIELD);
            this.personId = getFieldValue(data, PERSON_ID_FIELD);
            this.writtenStandard = getFieldValue(data, WRITTEN_STANDARD_FIELD);
            let __citizenship = getFieldValue(data, CITIZENSHIP_FIELD);
            if (__citizenship != null && typeof __citizenship === 'string') {
                this.citizenship = this.capitalizeFirstLetter(__citizenship.toLowerCase());
            } else {
                this.citizenship = '';
            }

            let __maritalStatus = getFieldValue(data, MARITAL_STATUS_FIELD);
            if (__maritalStatus != null && typeof __maritalStatus === 'string') {
                this.maritalStatus = __maritalStatus
                    .toLowerCase()
                    .replace(/_/g, ' ')
                    .replace(' eller enkemann', '/-mann');
                this.maritalStatus = this.capitalizeFirstLetter(__maritalStatus.toLowerCase());
            } else {
                this.maritalStatus = '';
            }

            if (!oldPersonIdent && this.personIdentNotNull) {
                this.loadNavUnitData();
                this.getVeilederIdent();
                this.getVeilederName();
                this.loadKrrData();
            }
        }
        if (error) {
            console.error(error);
        }
    }

    async loadNavUnitData() {
        try {
            const result = await getNavUnit({
                field: this.personCrmField,
                parentObject: this.objectApiName,
                parentRecordId: this.recordId,
                type: 'PERSON_LOCATION'
            });

            if (result && result.unit) {
                this.navUnit = result.unit;
                this.getFormattedLink();
            } else if (result && result.errorMessage) {
                console.error('Nav unit error:', result.errorMessage);
            }
        } catch (error) {
            console.error('Error loading nav unit data:', error);
        }
    }

    // Override field value with fresh data from KRR and keep the field value as fallback if KRR call fails
    async loadKrrData() {
        try {
            const result = await getKrrInformation({ personIdent: this.personIdent });
            if (result?.language) {
                this.writtenStandard = result.language;
            }
        } catch (error) {
            console.error('Error loading KRR data:', error);
        }
    }

    @wire(getPersonBadges, { personId: '$personId' })
    wiredPersonBadges(result) {
        this.handleBadgeSource('person', result);
    }

    @wire(getFullmaktBadges, { personId: '$personId' })
    wiredFullmaktBadges(result) {
        this.handleBadgeSource('fullmakt', result);
    }

    @wire(getArbeidssoekerBadges, { personIdent: '$personIdent' })
    wiredArbeidssoekerBadges(result) {
        this.handleBadgeSource('arbeidssoeker', result);
    }

    handleBadgeSource(source, { data, error }) {
        if (error) {
            console.error(`Error loading ${source} badges:`, error);
            this.badgeSources = { ...this.badgeSources, [source]: [] };
        } else if (data !== undefined) {
            try {
                const result = adaptBadgeResult(source, data);
                this.badgeSources = { ...this.badgeSources, [source]: result.badges };
                if (result.errors.length) {
                    console.error(`Error loading ${source} badges:`, result.errors);
                }
            } catch (adapterError) {
                console.error(`Invalid ${source} badge response:`, adapterError);
                this.badgeSources = { ...this.badgeSources, [source]: [] };
            }
        }
        this.setWiredBadge();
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
            ...this.badgeSources.fullmakt
        ];
        const order = [
            'securityMeasures',
            'isDeceased',
            'powerOfAttorney',
            'guardianshipOrFuturePowerOfAttorney',
            'spokenLanguageInterpreter',
            'degreeOfHearingAndVisualImpairment',
            'krr',
            'historicalGuardianship'
        ];
        this.badges = badges.sort((left, right) => order.indexOf(left.name) - order.indexOf(right.name));
        this.dateOfDeath = this.badges.find((badge) => badge.name === 'isDeceased')?.badgeContent?.[0]?.dateOfDeath;
        this.setUuAlertText();
    }

    async getFormattedLink() {
        if (!this.navUnit) {
            return;
        }

        try {
            const list = await getNavLinks();
            if (!Array.isArray(list)) throw new Error('Nav links returned invalid data');

            const onlineCheck = list.find((unit) => unit.enhetNr === this.navUnit.unitNr);
            if (onlineCheck) {
                this.formattedUnitLink = 'https://www.nav.no' + onlineCheck.path;
                return;
            }

            this.formattedUnitLink = `https://www.nav.no/kontor/${this.navUnit.navn
                .replace(/\.\s/g, '.')
                .replace(/[\s/]/g, '-')
                .normalize('NFD')
                .replace(/[\u0300-\u036f]/g, '')}`;
        } catch (error) {
            console.error('Failed to format Nav link:', error);
            this.formattedUnitLink = 'https://www.nav.no'; // fallback safe link
        }
    }

    viewOppfolging() {
        this.aktivitetsPageRef = {
            type: 'standard__navItemPage',
            attributes: {
                apiName: 'Aktivitetsplan'
            },
            state: {
                c__ActorId: this.actorId,
                c__firstName: this.firstName,
                c__pName: this.personIdent,
                c__veilederName: this.veilederName,
                c__underOppfolging: this.underOppfolging,
                c__veilederIdent: this.veilederIdent
            }
        };
        this[NavigationMixin.GenerateUrl](this.aktivitetsPageRef);
        this[NavigationMixin.Navigate](this.aktivitetsPageRef);
    }

    viewMeldekort() {
        this.aktivitetsPageRef = {
            type: 'standard__navItemPage',
            attributes: {
                apiName: 'NKS_Arenaytelser'
            },
            state: {
                c__personId: this.personId
            }
        };
        this[NavigationMixin.GenerateUrl](this.aktivitetsPageRef);
        this[NavigationMixin.Navigate](this.aktivitetsPageRef);
    }

    onKeyPressHandler(event) {
        if (event.key === 'Enter' || event.key === ' ') {
            this.onClickHandler(event);
        }
    }

    onClickHandler(event) {
        const selectedBadge = event.target.dataset.id;
        const cmp = this.template.querySelector(
            `.badge-wrapper[data-id="${selectedBadge}"] c-nks-person-highlight-panel-badge-content`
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

    handleCopy(event) {
        const hiddenInput = document.createElement('input');
        const eventValue = event.currentTarget.value;
        hiddenInput.value = eventValue;
        document.body.appendChild(hiddenInput);
        hiddenInput.focus();
        hiddenInput.select();
        try {
            // eslint-disable-next-line @locker/locker/distorted-document-exec-command
            const successful = document.execCommand('copy');
            if (!successful) this.showCopyToast('error');
        } catch (error) {
            this.showCopyToast('error');
        }

        document.body.removeChild(hiddenInput);
        event.currentTarget.focus();
    }

    capitalizeFirstLetter(str) {
        return str.charAt(0).toUpperCase() + str.slice(1);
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
}

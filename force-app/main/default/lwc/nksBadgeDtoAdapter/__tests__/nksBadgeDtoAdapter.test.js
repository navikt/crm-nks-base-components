import { createElement } from 'lwc';
import { adaptBadgeResult } from 'c/nksBadgeDtoAdapter';
import BadgeContent from 'c/nksPersonHighlightPanelBadgeContent';

jest.mock(
    'c/ytFormattedDate',
    () => {
        const { LightningElement, registerDecorators } = require('lwc');
        class FormattedDate extends LightningElement {}
        registerDecorators(FormattedDate, {
            publicProps: { date: { config: 0 }, useMonthName: { config: 0 }, includeTime: { config: 0 } }
        });
        return { __esModule: true, default: FormattedDate };
    },
    { virtual: true }
);

function personResult(fields = {}) {
    return {
        isNavEmployee: false,
        confidentialityLabel: null,
        securityMeasures: [],
        death: null,
        deathLabel: 'Død',
        hasGuardianship: false,
        guardianships: [],
        languages: [],
        languageLabel: 'Talespråktolk',
        impairmentLabel: null,
        krrLabel: null,
        errors: [],
        ...fields
    };
}

describe('adaptBadgeResult', () => {
    it('assembles person badges in the existing order with source-provided labels', () => {
        const result = adaptBadgeResult(
            'person',
            personResult({
                isNavEmployee: true,
                confidentialityLabel: 'Skjermet adresse - fortrolig',
                securityMeasures: [{ id: 'measure-1', SecurityMeasure: 'Telefonisk utestengelse' }],
                death: { id: 'death', dateOfDeath: '2026-10-01' },
                hasGuardianship: true,
                guardianships: [{ id: 'guardian-1' }],
                languages: [{ id: 'EN', language: 'Engelsk (EN)' }],
                impairmentLabel: 'Nedsatt hørsel',
                krrLabel: 'Reservert i KRR'
            })
        );

        expect(result.badges.map(({ name, label }) => ({ name, label }))).toEqual([
            { name: 'isNavEmployee', label: 'Skjermet person (Nav Ansatt)' },
            { name: 'isConfidential', label: 'Skjermet adresse - fortrolig' },
            { name: 'securityMeasures', label: '1 sikkerhetstiltak' },
            { name: 'isDeceased', label: 'Død' },
            { name: 'guardianshipOrFuturePowerOfAttorney', label: 'Vergemål' },
            { name: 'spokenLanguageInterpreter', label: 'Talespråktolk' },
            { name: 'degreeOfHearingAndVisualImpairment', label: 'Nedsatt hørsel' },
            { name: 'krr', label: 'Reservert i KRR' }
        ]);
    });

    it.each([
        ['securityMeasures', 'SecurityMeasure', { id: 'measure-1', SecurityMeasure: 'Telefonisk utestengelse' }],
        ['languages', 'SpokenLanguagesInterpreter', { id: 'EN', language: 'Engelsk (EN)' }],
        [
            'guardianships',
            'GuardianshipOrFuturePowerOfAttorney',
            {
                id: 'guardian-1',
                typeLabel: 'Voksen',
                motpartLabel: 'Verge: Navnesen - 12345678901',
                embete: 'Statsforvalteren',
                folkeregistermetadata: { gyldighetstidspunkt: '2025-01-01T12:00:00Z', opphoerstidspunkt: null },
                vergeEllerFullmektig: { tjenesteomraadeLabel: 'Arbeid og aktivitet' }
            }
        ]
    ])('passes person %s content through unchanged', (property, type, content) => {
        const data = Object.freeze([Object.freeze(content)]);
        const input = Object.freeze(personResult({ [property]: data, hasGuardianship: property === 'guardianships' }));
        const result = adaptBadgeResult('person', input);

        expect(result.badges).toHaveLength(1);
        expect(result.badges[0]).toMatchObject({
            badgeContentType: type,
            clickable: true,
            tabindex: '0',
            iconName: '',
            iconAltText: ''
        });
        expect(result.badges[0].badgeContent).toBe(data);
        expect(result.badges[0].badgeContent[0]).toBe(content);
    });

    it('retains the death badge when the date is unknown', () => {
        const death = Object.freeze({ id: 'death', dateOfDeath: null });
        const result = adaptBadgeResult('person', personResult({ death }));
        expect(result.badges[0]).toMatchObject({
            name: 'isDeceased',
            badgeContentType: 'IsDeceased',
            clickable: true
        });
        expect(result.badges[0].badgeContent[0]).toBe(death);
    });

    it('preserves the non-interactive guardianship badge and partial source errors', () => {
        const errors = ['Kunne ikke lese vergemålsdetaljer'];
        const result = adaptBadgeResult('person', personResult({ hasGuardianship: true, errors }));
        expect(result.badges).toHaveLength(1);
        expect(result.badges[0]).toMatchObject({
            name: 'guardianshipOrFuturePowerOfAttorney',
            clickable: false,
            tabindex: null,
            badgeContent: null,
            badgeContentType: null
        });
        expect(result.errors).toBe(errors);
    });

    it('passes active and historical Fullmakt content through without reconstructing it', () => {
        const active = Object.freeze([
            {
                id: '0',
                fullmektig: '12345678901',
                navn: 'Name: with punctuation',
                fullmektigLabel: 'Name: with punctuation - 12345678901',
                gyldigFraOgMed: '2026-09-29',
                gyldigTilOgMed: null,
                periode: '29.09.2026- Tidsubegrenset',
                omraader: [{ themeGroup: 'Arbeid: aktivitet', temaString: 'Aa-registeret' }]
            }
        ]);
        const history = Object.freeze([
            {
                id: '0',
                fullmektigLabel: 'Fullmektig - 12345678901',
                periode: '2020-2021',
                status: 'Avsluttet',
                omraader: []
            }
        ]);
        const result = adaptBadgeResult('fullmakt', Object.freeze({ active, history, errors: [] }));

        expect(result.badges.map(({ name, label, badgeContentType }) => ({ name, label, badgeContentType }))).toEqual([
            { name: 'powerOfAttorney', label: 'Fullmakt', badgeContentType: 'PowerOfAttorney' },
            {
                name: 'historicalGuardianship',
                label: 'Historiske fullmakter',
                badgeContentType: 'HistoricalPowerOfAttorney'
            }
        ]);
        expect(result.badges[0].badgeContent).toBe(active);
        expect(result.badges[1].badgeContent).toBe(history);
    });

    it.each(['active', 'history'])('preserves available Fullmakt %s alongside reported errors', (property) => {
        const errors = ['Fullmakt source failed'];
        const result = adaptBadgeResult('fullmakt', { active: [], history: [], [property]: [{ id: '0' }], errors });
        expect(result.badges).toHaveLength(1);
        expect(result.badges[0].name).toBe(property === 'active' ? 'powerOfAttorney' : 'historicalGuardianship');
        expect(result.errors).toBe(errors);
    });

    it('creates a non-interactive badge for an active jobseeker', () => {
        const result = adaptBadgeResult('arbeidssoeker', { isRegistered: true, errors: [] });
        expect(result.badges).toEqual([
            expect.objectContaining({
                name: 'arbeidssoeker',
                label: 'Arbeidssøker',
                clickable: false,
                badgeContent: null,
                badgeContentType: null
            })
        ]);
    });

    it.each([
        [1, '1 åpen STO'],
        [2, '2 åpne STO-er']
    ])('counts %s STO threads and preserves their navigation data', (count, label) => {
        const thread = Object.freeze({
            Id: 'a01000000000001AAA',
            CRM_Thread_Type__c: 'Søknad',
            STO_Category__c: 'Arbeid',
            CRM_Latest_Message_Datetime__c: '2026-10-05T12:00:00Z'
        });
        const openStoQueues = Object.freeze([
            {
                id: 'openSTO',
                queue: 'Åpne STO-er',
                threadSize: count,
                threadList: count === 1 ? [thread] : [thread, thread]
            }
        ]);
        const result = adaptBadgeResult('case', { openStoQueues, errors: [] });
        expect(result.badges[0]).toMatchObject({
            name: 'openSTO',
            label,
            badgeContentType: 'OpenSTO',
            clickable: true
        });
        expect(result.badges[0].badgeContent).toBe(openStoQueues);
        expect(result.badges[0].badgeContent[0].threadList[0]).toBe(thread);
    });

    it('shows one total STO badge with expandable details grouped by category', async () => {
        const openStoQueues = [
            {
                queue: 'Arbeid',
                threadSize: 2,
                threadList: [
                    { Id: '1', CRM_Thread_Type__c: 'STO', CRM_Latest_Message_Datetime__c: '2026-12-03T10:20:00Z' },
                    { Id: '2', CRM_Thread_Type__c: 'STO', CRM_Latest_Message_Datetime__c: '2026-12-02T10:20:00Z' }
                ]
            },
            {
                queue: 'Pensjon',
                threadSize: 1,
                threadList: [
                    { Id: '3', CRM_Thread_Type__c: 'STO', CRM_Latest_Message_Datetime__c: '2026-12-01T10:20:00Z' }
                ]
            }
        ];
        const { badges } = adaptBadgeResult('case', { openStoQueues, errors: [] });
        expect(badges).toHaveLength(1);
        expect(badges[0]).toMatchObject({
            label: '3 åpne STO-er',
            clickable: true,
            badgeContentType: 'OpenSTO'
        });

        const content = createElement('c-nks-person-highlight-panel-badge-content', { is: BadgeContent });
        content.type = badges[0].badgeContentType;
        content.badgeData = badges[0].badgeContent;
        content.badgeStyling = badges[0].styling;
        document.body.appendChild(content);
        expect(content.shadowRoot.querySelector('.backgroundStyling')).toBeNull();

        content.shownBadge = 'OpenSTO';
        await Promise.resolve();
        expect(content.shadowRoot.querySelector('strong').textContent).toBe('Åpne Skriv Til Oss');
        expect([...content.shadowRoot.querySelectorAll('h2')].map((heading) => heading.textContent.trim())).toEqual([
            'Arbeid (2)',
            'Pensjon (1)'
        ]);
        expect([...content.shadowRoot.querySelectorAll('a')].map((link) => link.dataset.id)).toEqual(['1', '2', '3']);
        document.body.removeChild(content);
    });

    it.each([
        ['person', personResult()],
        ['fullmakt', { active: [], history: [], errors: [] }],
        ['arbeidssoeker', { isRegistered: false, errors: [] }],
        ['case', { openStoQueues: [], errors: [] }]
    ])('does not create badges for an empty %s source', (source, data) => {
        expect(adaptBadgeResult(source, data).badges).toEqual([]);
    });

    it('preserves all existing themes and interactive styles', () => {
        const person = adaptBadgeResult(
            'person',
            personResult({
                isNavEmployee: true,
                confidentialityLabel: 'Fortrolig',
                securityMeasures: [{ id: '0' }],
                death: { id: 'death', dateOfDeath: null }
            })
        ).badges;
        const fullmakt = adaptBadgeResult('fullmakt', {
            active: [{ id: '0' }],
            history: [{ id: '0' }],
            errors: []
        }).badges;
        const sto = adaptBadgeResult('case', { openStoQueues: [{ threadList: [{ Id: '1' }] }], errors: [] }).badges;
        const themes = ['error', 'error', 'error', 'warning', 'warning', 'shade', 'success'];
        [...person, ...fullmakt, ...sto].forEach((badge, index) => {
            expect(badge.styling).toBe(
                `slds-theme_${themes[index]} slds-m-left_x-small slds-m-vertical_xx-small ${
                    badge.clickable ? 'pointer ' : ''
                }slds-badge`
            );
        });
    });

    it.each([null, {}, { errors: null }])('rejects malformed source results (%s)', (result) => {
        expect(() => adaptBadgeResult('person', result)).toThrow('Invalid badge source result');
    });

    it.each([
        ['person', personResult({ securityMeasures: null })],
        ['person', personResult({ guardianships: {} })],
        ['person', personResult({ languages: undefined })],
        ['person', personResult({ isNavEmployee: 'true' })],
        ['person', personResult({ hasGuardianship: null })],
        ['fullmakt', { active: [], history: null, errors: [] }],
        ['fullmakt', { active: {}, history: [], errors: [] }],
        ['arbeidssoeker', { isRegistered: null, errors: [] }],
        ['case', { openStoQueues: null, errors: [] }],
        ['case', { openStoQueues: [{ threadList: null }], errors: [] }],
        ['case', { openStoQueues: [null], errors: [] }]
    ])('rejects malformed %s source data', (source, data) => {
        expect(() => adaptBadgeResult(source, data)).toThrow(`Invalid ${source} badge source result`);
    });

    it('rejects unknown sources', () => {
        expect(() => adaptBadgeResult('unknown', { errors: [] })).toThrow('Unknown badge source: unknown');
    });
});

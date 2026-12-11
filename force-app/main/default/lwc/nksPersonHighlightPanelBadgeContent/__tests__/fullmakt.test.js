import { createElement } from 'lwc';
import BadgeContent from 'c/nksPersonHighlightPanelBadgeContent';

jest.mock(
    'c/ytFormattedDate',
    () => {
        const { LightningElement } = jest.requireActual('lwc');
        return class extends LightningElement {};
    },
    { virtual: true }
);

describe('fullmakt content', () => {
    afterEach(() => {
        while (document.body.firstChild) {
            document.body.removeChild(document.body.firstChild);
        }
    });

    it.each(['PowerOfAttorney', 'HistoricalPowerOfAttorney'])(
        'renders the shared display model for %s',
        async (type) => {
            const element = createElement('c-nks-person-highlight-panel-badge-content', { is: BadgeContent });
            element.type = type;
            element.shownBadge = type;
            element.badgeData = [
                {
                    id: 'fullmakt-1',
                    fullmektig: '12345678901',
                    navn: 'Ada',
                    fullmektigLabel: 'Ada - 12345678901',
                    periode: '01.01.2026- Tidsubegrenset',
                    status: 'Avsluttet',
                    omraader: [{ themeGroup: 'Andre områder', temaString: 'NEW' }]
                },
                {
                    id: 'fullmakt-2',
                    fullmektig: '10987654321',
                    navn: null,
                    fullmektigLabel: '10987654321',
                    periode: '01.01.2025-02.01.2025',
                    status: 'Utløpt',
                    omraader: []
                }
            ];
            document.body.appendChild(element);
            await Promise.resolve();

            const text = element.shadowRoot.textContent;
            expect(text).toContain('Ada - 12345678901');
            expect(text.match(/12345678901/g)).toHaveLength(1);
            expect(text.match(/10987654321/g)).toHaveLength(1);
            expect(text).toContain('01.01.2026- Tidsubegrenset');
            expect(text).toContain('01.01.2025-02.01.2025');
            expect(text).toContain('Andre områder');
            expect(text).toContain('NEW');
            expect(text.includes('Avsluttet')).toBe(type === 'HistoricalPowerOfAttorney');
            expect(text.includes('Utløpt')).toBe(type === 'HistoricalPowerOfAttorney');
        }
    );
});

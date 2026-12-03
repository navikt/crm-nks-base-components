const CONTENT_TYPES = {
    securityMeasures: 'SecurityMeasure',
    isDeceased: 'IsDeceased',
    powerOfAttorney: 'PowerOfAttorney',
    guardianshipOrFuturePowerOfAttorney: 'GuardianshipOrFuturePowerOfAttorney',
    spokenLanguageInterpreter: 'SpokenLanguagesInterpreter',
    historicalGuardianship: 'HistoricalPowerOfAttorney',
    openSTO: 'OpenSTO'
};

const THEMES = {
    isNavEmployee: 'error',
    isConfidential: 'error',
    securityMeasures: 'error',
    openSTO: 'success',
    historicalGuardianship: 'shade'
};

function createBadge(name, label, content = null) {
    const clickable = content != null && content.length > 0;
    const theme = THEMES[name] || 'warning';
    const styling = `slds-theme_${theme} slds-m-left_x-small slds-m-vertical_xx-small ${
        clickable ? 'pointer ' : ''
    }slds-badge`;

    return {
        name,
        label,
        styling,
        iconName: '',
        iconAltText: '',
        clickable,
        tabindex: clickable ? '0' : null,
        badgeContent: clickable ? content : null,
        badgeContentType: clickable ? CONTENT_TYPES[name] : null
    };
}

function personBadges(result) {
    if (
        !Array.isArray(result.securityMeasures) ||
        !Array.isArray(result.guardianships) ||
        !Array.isArray(result.languages) ||
        typeof result.isNavEmployee !== 'boolean' ||
        typeof result.hasGuardianship !== 'boolean'
    ) {
        throw new Error('Invalid person badge source result');
    }
    const badges = [];
    if (result.isNavEmployee) {
        badges.push(createBadge('isNavEmployee', 'Skjermet person (Nav Ansatt)'));
    }
    if (result.confidentialityLabel) {
        badges.push(createBadge('isConfidential', result.confidentialityLabel));
    }
    if (result.securityMeasures.length) {
        badges.push(
            createBadge(
                'securityMeasures',
                `${result.securityMeasures.length} sikkerhetstiltak`,
                result.securityMeasures
            )
        );
    }
    if (result.death) {
        badges.push(createBadge('isDeceased', result.deathLabel, [result.death]));
    }
    if (result.hasGuardianship) {
        badges.push(createBadge('guardianshipOrFuturePowerOfAttorney', 'Vergemål', result.guardianships));
    }
    if (result.languages.length) {
        badges.push(createBadge('spokenLanguageInterpreter', result.languageLabel, result.languages));
    }
    if (result.impairmentLabel) {
        badges.push(createBadge('degreeOfHearingAndVisualImpairment', result.impairmentLabel));
    }
    if (result.krrLabel) {
        badges.push(createBadge('krr', result.krrLabel));
    }
    return badges;
}

function fullmaktBadges(result) {
    if (!Array.isArray(result.current) || !Array.isArray(result.history)) {
        throw new Error('Invalid fullmakt badge source result');
    }
    const badges = [];
    if (result.current.length) {
        badges.push(createBadge('powerOfAttorney', 'Fullmakt', result.current));
    }
    if (result.history.length) {
        badges.push(createBadge('historicalGuardianship', 'Historiske fullmakter', result.history));
    }
    return badges;
}

function arbeidssoekerBadges(result) {
    if (typeof result.isRegistered !== 'boolean') {
        throw new Error('Invalid arbeidssoeker badge source result');
    }
    return result.isRegistered ? [createBadge('arbeidssoeker', 'Arbeidssøker')] : [];
}

function caseBadges(result) {
    if (
        !Array.isArray(result.openStoQueues) ||
        result.openStoQueues.some((queue) => !Array.isArray(queue?.threadList))
    ) {
        throw new Error('Invalid case badge source result');
    }
    const count = result.openStoQueues.reduce((total, queue) => total + queue.threadList.length, 0);
    return count
        ? [createBadge('openSTO', `${count}${count === 1 ? ' åpen STO' : ' åpne STO-er'}`, result.openStoQueues)]
        : [];
}

export function adaptBadgeResult(source, result) {
    if (!result || !Array.isArray(result.errors)) {
        throw new Error('Invalid badge source result');
    }
    let badges;
    switch (source) {
        case 'person':
            badges = personBadges(result);
            break;
        case 'fullmakt':
            badges = fullmaktBadges(result);
            break;
        case 'arbeidssoeker':
            badges = arbeidssoekerBadges(result);
            break;
        case 'case':
            badges = caseBadges(result);
            break;
        default:
            throw new Error(`Unknown badge source: ${source}`);
    }
    return { badges, errors: result.errors };
}

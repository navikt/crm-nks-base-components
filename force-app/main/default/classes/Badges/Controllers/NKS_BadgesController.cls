public with sharing class NKS_BadgesController {
    @AuraEnabled(cacheable=true)
    public static NKS_PersonBadgeResult getPersonBadges(Id personId) {
        NKS_PersonBadgeResult result = new NKS_PersonBadgeResult();
        if (personId == null) {
            return result;
        }
        try {
            NKS_BadgeService.loadPerson(personId, result);
        } catch (Exception error) {
            result.reportError('Kunne ikke hente personbadger', error);
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static NKS_FullmaktBadgeResult getFullmaktBadges(Id personId) {
        NKS_FullmaktBadgeResult result = new NKS_FullmaktBadgeResult();
        if (personId == null) {
            return result;
        }
        try {
            NKS_BadgeService.loadFullmakt(personId, result);
        } catch (Exception error) {
            result.reportError('Kunne ikke hente fullmakter', error);
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static NKS_ArbeidssoekerBadgeResult getArbeidssoekerBadges(String personIdent) {
        NKS_ArbeidssoekerBadgeResult result = new NKS_ArbeidssoekerBadgeResult();
        if (String.isBlank(personIdent)) {
            return result;
        }
        try {
            NKS_BadgeService.loadArbeidssoeker(personIdent, result);
        } catch (Exception error) {
            result.reportError('Kunne ikke hente arbeidssøkerstatus', error);
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static NKS_CaseBadgeResult getCaseBadges(Id caseId) {
        NKS_CaseBadgeResult result = new NKS_CaseBadgeResult();
        if (caseId == null) {
            return result;
        }
        try {
            NKS_StoBadgeService.load(caseId, result);
        } catch (Exception error) {
            result.reportError('Kunne ikke hente åpne STO-er', error);
        }
        return result;
    }
}

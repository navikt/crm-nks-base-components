public with sharing class NKS_FullmaktBadgeSource {
    public static List<NKS_FullmaktController.Fullmaktsgiver> current(String personIdent) {
        String body = responseBody(FullmaktService.getFullmaktsgiver(personIdent));
        List<NKS_FullmaktController.FullmaktsgiverWrapper> records = (List<NKS_FullmaktController.FullmaktsgiverWrapper>) JSON.deserialize(
            body,
            List<NKS_FullmaktController.FullmaktsgiverWrapper>.class
        );
        if (records == null) {
            throw new NKS_BadgeService.BadgeSourceException('Ugyldig fullmaktssvar');
        }
        Set<String> themes = new Set<String>();
        for (NKS_FullmaktController.FullmaktsgiverWrapper record : records) {
            collectThemes(record.omraade, themes);
        }
        Map<String, String> themeNames = themeNames(themes);
        List<NKS_FullmaktController.Fullmaktsgiver> items = new List<NKS_FullmaktController.Fullmaktsgiver>();
        for (NKS_FullmaktController.FullmaktsgiverWrapper record : records) {
            items.add(new NKS_FullmaktController.Fullmaktsgiver(record, themeNames));
        }
        return items;
    }

    public static List<NKS_FullmaktController.FullmaktsgiverHistorikk> history(String personIdent) {
        String body = responseBody(FullmaktService.getFullmaktsgiverHistorikk(personIdent));
        List<NKS_FullmaktController.HistorikkWrapper> records = (List<NKS_FullmaktController.HistorikkWrapper>) JSON.deserialize(
            body,
            List<NKS_FullmaktController.HistorikkWrapper>.class
        );
        if (records == null) {
            throw new NKS_BadgeService.BadgeSourceException('Ugyldig historikksvar');
        }
        List<NKS_FullmaktController.HistorikkEndringer> changes = new List<NKS_FullmaktController.HistorikkEndringer>();
        Set<String> themes = new Set<String>();
        for (NKS_FullmaktController.HistorikkWrapper record : records) {
            if (record.fullmaktEndringsloggDetails == null || record.fullmaktEndringsloggDetails.isEmpty()) {
                continue;
            }
            NKS_FullmaktController.HistorikkEndringer change = record.fullmaktEndringsloggDetails[0];
            if (
                change != null &&
                (change.opphoert == true || (change.gyldigTilOgMed != null && change.gyldigTilOgMed < Date.today()))
            ) {
                changes.add(change);
                collectThemes(change.omraade, themes);
                if (changes.size() == 3) {
                    break;
                }
            }
        }
        Map<String, String> themeNames = themeNames(themes);
        List<NKS_FullmaktController.FullmaktsgiverHistorikk> items = new List<NKS_FullmaktController.FullmaktsgiverHistorikk>();
        for (NKS_FullmaktController.HistorikkEndringer change : changes) {
            items.add(new NKS_FullmaktController.FullmaktsgiverHistorikk(change, themeNames));
        }
        return items;
    }

    private static String responseBody(HttpResponse response) {
        if (response.getStatusCode() != 200) {
            throw new NKS_BadgeService.BadgeSourceException('Fullmakt-API: HTTP ' + response.getStatusCode());
        }
        return response.getBody();
    }

    private static void collectThemes(List<NKS_FullmaktController.Omraade> areas, Set<String> themes) {
        if (areas != null) {
            for (NKS_FullmaktController.Omraade area : areas) {
                themes.add(area.tema);
            }
        }
    }

    private static Map<String, String> themeNames(Set<String> themes) {
        Map<String, String> names = new Map<String, String>();
        if (!themes.isEmpty()) {
            for (Common_Code__c code : [
                SELECT Name, CRM_Code__c
                FROM Common_Code__c
                WHERE CRM_Code_Set__c = 'Tema' AND CRM_Code__c IN :themes
                WITH USER_MODE
            ]) {
                names.put(code.CRM_Code__c, code.Name);
            }
        }
        return names;
    }
}

public with sharing class NKS_FullmaktController {
    private static Map<String, Set<String>> fullmaktThemesByGroups = new Map<String, Set<String>>{
        'Arbeid' => new Set<String>{
            'AAP',
            'AAR',
            'DAG',
            'FOS',
            'IND',
            'KLL',
            'OPP',
            'SAP',
            'TSO',
            'TSR',
            'VEN',
            'YRK'
        },
        'Familie' => new Set<String>{ 'BAR', 'BID', 'ENF', 'FAR', 'FOR', 'GRA', 'GRU', 'KON', 'OMS' },
        'Helse' => new Set<String>{ 'SYK', 'SYM', 'UFO' },
        'Hjelpemidler' => new Set<String>{ 'BIL', 'HEL', 'HJE' },
        'Pensjon' => new Set<String>{ 'EYB', 'EYO', 'FIP', 'PEN', 'SUP' },
        'Øvrig' => new Set<String>{ 'AGR', 'ERS', 'FEI', 'GEN', 'MED', 'RPO', 'SAK', 'SER', 'UFM', 'TRY' }
    };

    public static Fullmakter getAllFullmakter(String personIdent) {
        HttpResponse response = FullmaktService.getAllFullmakter(personIdent);
        if (response.getStatusCode() != 200) {
            throw new FullmaktException('Fullmakt-API: HTTP ' + response.getStatusCode());
        }
        List<Fullmakt> fullmakter = (List<Fullmakt>) JSON.deserialize(response.getBody(), List<Fullmakt>.class);
        if (fullmakter == null) {
            throw new FullmaktException('Ugyldig fullmaktssvar');
        }
        Set<String> themes = new Set<String>();
        Set<String> idents = new Set<String>();
        List<Fullmakt> readableFullmakter = new List<Fullmakt>();
        for (Fullmakt fullmakt : fullmakter) {
            if (fullmakt.leserettigheter.isEmpty()) {
                continue;
            }
            readableFullmakter.add(fullmakt);
            themes.addAll(fullmakt.leserettigheter);
            idents.add(fullmakt.fullmektig);
        }
        Map<String, String> themeNames = themeNames(themes);
        Map<String, String> names = NKS_PersonNameUtility.getNames(idents);
        readableFullmakter.sort(new LatestChangeComparator());
        Fullmakter result = new Fullmakter();
        for (Fullmakt fullmakt : readableFullmakter) {
            Endring latestOpphoer = fullmakt.latestOpphoerChange();
            FullmaktVisning item = new FullmaktVisning(
                fullmakt,
                names.get(fullmakt.fullmektig),
                latestOpphoer == null ? null : latestOpphoer.hendelse,
                themeNames
            );
            if (item.opphoert) {
                result.history.add(item);
            } else if (fullmakt.gyldigFraOgMed <= Date.today()) {
                result.active.add(item);
            }
        }
        return result;
    }

    private static Map<String, String> themeNames(Set<String> themes) {
        Map<String, String> names = new Map<String, String>();
        if (!themes.isEmpty()) {
            for (Common_Code__c code : [
                SELECT Name, CRM_Code__c
                FROM Common_Code__c
                WHERE CRM_Code_Set__c = 'Tema' AND CRM_Code__c IN :themes
            ]) {
                names.put(code.CRM_Code__c, code.Name);
            }
        }
        return names;
    }

    private static String formatDate(Date d) {
        return d == null ? null : DateTime.newInstance(d, Time.newInstance(0, 0, 0, 0)).format('dd.MM.yyyy');
    }

    private static List<OmraadeGroup> getFormattedOmraadeList(List<String> themes, Map<String, String> themeNames) {
        List<OmraadeGroup> formattedList = new List<OmraadeGroup>();
        Set<String> allThemes = new Set<String>(themes);
        Set<String> ungroupedThemes = new Set<String>(themes);
        List<String> groups = new List<String>(fullmaktThemesByGroups.keySet());
        groups.sort();
        for (String themeGroup : groups) {
            Set<String> themesInThemeGroup = fullmaktThemesByGroups.get(themeGroup);
            List<String> labels = new List<String>();
            if (themeGroup != 'Helse' && allThemes.containsAll(themesInThemeGroup)) {
                labels.add('Gjelder alle ytelser');
            } else {
                for (String theme : allThemes) {
                    if (themesInThemeGroup.contains(theme)) {
                        labels.add(themeNames.containsKey(theme) ? themeNames.get(theme) : theme);
                    }
                }
            }
            labels.sort();
            if (!labels.isEmpty()) {
                formattedList.add(new OmraadeGroup(themeGroup, labels));
            }
            ungroupedThemes.removeAll(themesInThemeGroup);
        }
        if (!ungroupedThemes.isEmpty()) {
            List<String> labels = new List<String>();
            for (String theme : ungroupedThemes) {
                labels.add(themeNames.containsKey(theme) ? themeNames.get(theme) : theme);
            }
            labels.sort();
            formattedList.add(new OmraadeGroup('Andre områder', labels));
        }
        return formattedList;
    }

    public class Fullmakter {
        public List<FullmaktVisning> active = new List<FullmaktVisning>();
        public List<FullmaktVisning> history = new List<FullmaktVisning>();
    }

    public virtual class FullmaktRettigheter {
        public Date gyldigFraOgMed;
        public Date gyldigTilOgMed;
        public List<String> leserettigheter;
        public List<String> skriverettigheter;
    }

    public class Fullmakt extends FullmaktRettigheter {
        public String fullmaktId;
        public String fullmaktsgiver;
        public String fullmektig;
        public List<Endring> endringslogg;

        private Endring latestChange() {
            return latestChange(false);
        }

        private Endring latestOpphoerChange() {
            return latestChange(true);
        }

        private Endring latestChange(Boolean opphoerOnly) {
            Endring latest;
            if (endringslogg == null) {
                return null;
            }
            for (Endring change : endringslogg) {
                if (
                    opphoerOnly &&
                    change.hendelse != 'OPPHOER_AV_BRUKER' &&
                    change.hendelse != 'OPPHOER_AV_NAV'
                ) {
                    continue;
                }
                if (
                    latest == null ||
                    change.registrert > latest.registrert ||
                    (change.registrert == latest.registrert &&
                    change.endringId > latest.endringId)
                ) {
                    latest = change;
                }
            }
            return latest;
        }
    }

    public class Endring extends FullmaktRettigheter {
        public Long endringId;
        public Datetime registrert;
        public String registrertAv;
        public String kilde;
        public String hendelse;
    }

    private class LatestChangeComparator implements Comparator<Fullmakt> {
        public Integer compare(Fullmakt left, Fullmakt right) {
            Endring leftChange = left.latestChange();
            Endring rightChange = right.latestChange();
            Datetime leftDate = leftChange == null ? null : leftChange.registrert;
            Datetime rightDate = rightChange == null ? null : rightChange.registrert;
            if (leftDate == rightDate) {
                return 0;
            }
            return leftDate == null || (rightDate != null && leftDate < rightDate) ? 1 : -1;
        }
    }

    public class FullmaktVisning {
        private String opphoerHendelse;

        @AuraEnabled
        public String fullmektig;
        @AuraEnabled
        public String navn;
        @AuraEnabled
        public String fullmektigLabel {
            get {
                return String.isNotBlank(navn) ? navn + ' - ' + fullmektig : fullmektig;
            }
        }
        @AuraEnabled
        public List<OmraadeGroup> omraader;
        @AuraEnabled
        public Date gyldigFraOgMed;
        @AuraEnabled
        public Date gyldigTilOgMed;
        @AuraEnabled
        public String id;
        @AuraEnabled
        public Boolean opphoert;
        @AuraEnabled
        public String periode {
            get {
                if (gyldigFraOgMed != null && gyldigTilOgMed != null)
                    return formatDate(gyldigFraOgMed) + '-' + formatDate(gyldigTilOgMed);
                if (gyldigFraOgMed != null)
                    return formatDate(gyldigFraOgMed) + '- Tidsubegrenset';
                return '';
            }
        }
        @AuraEnabled
        public String status {
            get {
                if (opphoerHendelse == 'OPPHOER_AV_BRUKER')
                    return 'Avsluttet';
                if (opphoerHendelse == 'OPPHOER_AV_NAV')
                    return 'Utløpt';
                return 'Aktiv';
            }
        }

        public FullmaktVisning(
            Fullmakt fullmakt,
            String name,
            String latestOpphoerEvent,
            Map<String, String> omraadeNameByOmraadeTema
        ) {
            this.id = fullmakt.fullmaktId;
            this.fullmektig = fullmakt.fullmektig;
            this.navn = name;
            this.omraader = getFormattedOmraadeList(fullmakt.leserettigheter, omraadeNameByOmraadeTema);
            this.gyldigFraOgMed = fullmakt.gyldigFraOgMed;
            this.gyldigTilOgMed = fullmakt.gyldigTilOgMed;
            this.opphoerHendelse = latestOpphoerEvent;
            this.opphoert = latestOpphoerEvent == 'OPPHOER_AV_BRUKER' || latestOpphoerEvent == 'OPPHOER_AV_NAV';
        }
    }

    public class OmraadeGroup {
        @AuraEnabled
        public String themeGroup;
        @AuraEnabled
        public String temaString;

        public OmraadeGroup(String themeGroup, List<String> labels) {
            this.themeGroup = themeGroup;
            this.temaString = String.join(labels, ', ');
        }
    }

    public class FullmaktException extends Exception {
    }
}

public with sharing class NKS_BadgeService {
    private static final Map<String, String> GUARDIANSHIP_TYPES = new Map<String, String>{
        'ensligMindreaarigAsylsoeker' => 'Enslig mindreårig asylsøker',
        'ensligMindreaarigFlyktning' => 'Enslig mindreårig flyktning inklusive midlertidige saker for denne gruppen',
        'voksen' => 'Voksen',
        'midlertidigForVoksen' => 'Voksen midlertidig',
        'mindreaarig' => 'Mindreårig (unntatt EMF)',
        'midlertidigForMindreaarig' => 'Mindreårig midlertidig (unntatt EMF)',
        'forvaltningUtenforVergemaal' => 'Forvaltning utenfor vergemål',
        'stadfestetFremtidsfullmakt' => 'Fremtidsfullmakt'
    };

    public static void loadPerson(Id personId, NKS_PersonBadgeResult result) {
        requireType(personId, Person__c.SObjectType);
        String optionalField = 'HOT_DegreeOfHearingAndVisualImpairment__c';
        Boolean hasImpairment =
            Person__c.SObjectType.getDescribe().fields.getMap().containsKey(optionalField) &&
            Person__c.SObjectType.getDescribe().fields.getMap().get(optionalField).getDescribe().isAccessible();
        String query =
            'SELECT Id, INT_IsDeceased__c, INT_DateOfDeath__c, ' +
            'INT_GuardianshipOrFuturePowerOfAttorney__c, INT_SpokenLanguageIntepreter__c, ' +
            'INT_KRR_Reservation__c, INT_IsNavEmployee__c, INT_Confidential__c' +
            (hasImpairment ? ', toLabel(' + optionalField + ')' : '') +
            ', (SELECT Id, toLabel(INT_SecurityMeasure__c), INT_ValidFromDate__c, INT_ValidToDate__c ' +
            'FROM SecurityMeasures__r WHERE INT_ValidToDate__c = NULL OR INT_ValidToDate__c >= TODAY ORDER BY Id) ' +
            'FROM Person__c WHERE Id = :personId LIMIT 1';
        List<Person__c> personList = Database.queryWithBinds(
            query,
            new Map<String, Object>{ 'personId' => personId },
            AccessLevel.USER_MODE
        );
        if (personList.isEmpty()) {
            throw new BadgeSourceException('Personen finnes ikke eller er ikke tilgjengelig');
        }
        Person__c person = personList[0];
        loadAccessDetails(person, result);

        // Sikkerhetstiltak
        for (SecurityMeasure__c measure : person.SecurityMeasures__r) {
            result.securityMeasures.add(new NKS_SecurityMeasureBadgeContent(measure));
        }

        // If the person is deceased
        if (person.INT_IsDeceased__c == true) {
            result.death = new NKS_DeathBadgeContent(person.INT_DateOfDeath__c);
        }

        // Vergemål
        if (String.isNotBlank(person.INT_GuardianshipOrFuturePowerOfAttorney__c)) {
            result.hasGuardianship = true;
            try {
                addGuardianships(person.INT_GuardianshipOrFuturePowerOfAttorney__c, result);
            } catch (Exception error) {
                result.reportError('Kunne ikke lese vergemålsdetaljer', error);
            }
        }

        // If the person needs a translator
        if (String.isNotBlank(person.INT_SpokenLanguageIntepreter__c)) {
            Set<String> codes = new Set<String>(person.INT_SpokenLanguageIntepreter__c.split(';'));
            Map<String, String> languages = new Map<String, String>();
            for (Common_Code__c language : [
                SELECT Name, CRM_Code__c
                FROM Common_Code__c
                WHERE CRM_Code_set__c = 'Språk' AND CRM_Code__c IN :codes
                WITH USER_MODE
            ]) {
                languages.put(language.CRM_Code__c, language.Name);
            }
            List<String> sortedCodes = new List<String>(codes);
            sortedCodes.sort();
            for (String code : sortedCodes) {
                result.languages.add(
                    new NKS_LanguageBadgeContent(
                        code,
                        languages.containsKey(code)
                            ? languages.get(code).toLowerCase().capitalize() + ' (' + code + ')'
                            : code
                    )
                );
            }
        }

        // If the person has a hearing or visual impairment
        if (hasImpairment && String.isNotBlank((String) person.get(optionalField))) {
            result.impairmentLabel = (String) person.get(optionalField);
        }

        // If the person is reserved in KRR/Kontakt- og reservasjonsregisteret (Does not want to be contacted)
        if (person.INT_KRR_Reservation__c == true) {
            result.krrLabel = Person__c.INT_KRR_Reservation__c.getDescribe().getLabel();
        }
    }

    private static void loadAccessDetails(Person__c person, NKS_PersonBadgeResult result) {
        result.isNavEmployee = person.INT_IsNavEmployee__c == true;
        String confidentiality = person.INT_Confidential__c?.toUpperCase();
        if (confidentiality == 'FORTROLIG') {
            result.confidentialityLabel = 'Skjermet adresse - fortrolig';
        } else if (confidentiality == 'STRENGT_FORTROLIG' || confidentiality == 'STRENGT_FORTROLIG_UTLAND') {
            result.confidentialityLabel = 'Skjermet adresse - strengt fortrolig';
        }
    }

    private static void addGuardianships(String jsonData, NKS_PersonBadgeResult result) {
        List<Guardianship> guardianships = (List<Guardianship>) JSON.deserialize(jsonData, List<Guardianship>.class);
        if (guardianships == null) {
            throw new BadgeSourceException('Ugyldige vergemålsdata');
        }
        Set<String> idents = new Set<String>();
        for (Guardianship item : guardianships) {
            idents.add(item.vergeEllerFullmektig?.motpartsPersonident);
        }
        Map<String, String> names = NKS_PersonNameUtility.getNames(idents);
        List<NKS_GuardianshipBadgeContent> content = new List<NKS_GuardianshipBadgeContent>();
        for (Integer i = 0; i < guardianships.size(); i++) {
            Guardianship item = guardianships[i];
            NKS_GuardianshipBadgeContent detail = new NKS_GuardianshipBadgeContent();
            detail.id = String.valueOf(i);
            detail.typeLabel = GUARDIANSHIP_TYPES.containsKey(item.type)
                ? GUARDIANSHIP_TYPES.get(item.type)
                : item.type;
            Guardian guardian = item.vergeEllerFullmektig;
            if (guardian != null) {
                String name = names.get(guardian.motpartsPersonident);
                if (String.isBlank(name) && guardian.navn != null) {
                    List<String> parts = new List<String>();
                    for (
                        String part : new List<String>{
                            guardian.navn.fornavn,
                            guardian.navn.mellomnavn,
                            guardian.navn.etternavn
                        }
                    ) {
                        if (String.isNotBlank(part)) {
                            parts.add(part);
                        }
                    }
                    name = String.join(parts, ' ');
                }
                List<String> identity = new List<String>();
                if (String.isNotBlank(name)) {
                    identity.add(name);
                }
                if (String.isNotBlank(guardian.motpartsPersonident)) {
                    identity.add(guardian.motpartsPersonident);
                }
                detail.motpartLabel = String.join(identity, ' - ');
                List<String> areas = new List<String>();
                if (guardian.tjenesteomraade != null) {
                    for (ServiceArea area : guardian.tjenesteomraade) {
                        if (
                            area != null &&
                            area.tjenestevirksomhet == 'nav' &&
                            String.isNotBlank(area.tjenesteoppgave)
                        ) {
                            areas.add(area.tjenesteoppgave.replaceAll('([A-Z])', ' $1').toLowerCase().capitalize());
                        }
                    }
                }
                detail.vergeEllerFullmektig.tjenesteomraadeLabel = String.join(areas, ', ');
            }
            detail.embete = item.embete;
            if (item.folkeregistermetadata != null) {
                detail.folkeregistermetadata.gyldighetstidspunkt = item.folkeregistermetadata.gyldighetstidspunkt;
                detail.folkeregistermetadata.opphoerstidspunkt = item.folkeregistermetadata.opphoerstidspunkt;
            }
            content.add(detail);
        }
        result.guardianships = content;
    }

    public static void loadFullmakt(Id personId, NKS_FullmaktBadgeResult result) {
        requireType(personId, Person__c.SObjectType);
        List<Person__c> personList = [SELECT Id, Name FROM Person__c WHERE Id = :personId WITH USER_MODE];
        if (personList.isEmpty()) {
            throw new BadgeSourceException('Personen finnes ikke eller er ikke tilgjengelig');
        }
        NKS_FullmaktController.Fullmakter fullmakter = NKS_FullmaktController.getAllFullmakter(personList[0].Name);
        result.active = fullmakter.active;
        for (Integer i = 0; i < Math.min(3, fullmakter.history.size()); i++) {
            result.history.add(fullmakter.history[i]);
        }
    }

    public static void loadArbeidssoeker(String personIdent, NKS_ArbeidssoekerBadgeResult result) {
        List<Person__c> personList = [SELECT Id FROM Person__c WHERE Name = :personIdent WITH USER_MODE LIMIT 1];
        if (personList.isEmpty()) {
            throw new BadgeSourceException('Personen finnes ikke eller er ikke tilgjengelig');
        }
        HttpResponse apiResponse = new NKS_arbeidssokerregisteretService().getArbeidssoekerperiode(personIdent);
        if (apiResponse.getStatusCode() != 200) {
            throw new BadgeSourceException('Arbeidssøkerregisteret: HTTP ' + apiResponse.getStatusCode());
        }
        String response = apiResponse.getBody();
        if (String.isBlank(response)) {
            throw new BadgeSourceException('Arbeidssøkerregisteret returnerte ingen data');
        }
        List<ArbeidssoekerPeriod> periods = (List<ArbeidssoekerPeriod>) JSON.deserialize(
            response,
            List<ArbeidssoekerPeriod>.class
        );
        if (periods == null) {
            throw new BadgeSourceException('Ugyldige arbeidssøkerperioder');
        }
        for (ArbeidssoekerPeriod period : periods) {
            if (period == null) {
                throw new BadgeSourceException('Ugyldig arbeidssøkerperiode');
            }
            if (period.avsluttet == null) {
                result.isRegistered = true;
                return;
            }
        }
    }

    public static void requireType(Id recordId, Schema.SObjectType expectedType) {
        if (recordId.getSObjectType() != expectedType) {
            throw new BadgeSourceException('Wrong SObject type');
        }
    }

    private class ArbeidssoekerPeriod {
        public ArbeidssoekerEnd avsluttet;
    }
    private class ArbeidssoekerEnd {
        public String tidspunkt;
    }
    private class Guardianship {
        public String type;
        public String embete;
        public Guardian vergeEllerFullmektig;
        public Validity folkeregistermetadata;
    }
    private class Guardian {
        public PersonName navn;
        public String motpartsPersonident;
        public List<ServiceArea> tjenesteomraade;
    }
    private class PersonName {
        public String fornavn;
        public String mellomnavn;
        public String etternavn;
    }
    private class ServiceArea {
        public String tjenesteoppgave;
        public String tjenestevirksomhet;
    }
    private class Validity {
        public Datetime gyldighetstidspunkt;
        public Datetime opphoerstidspunkt;
    }
    public class BadgeSourceException extends Exception {
    }
}

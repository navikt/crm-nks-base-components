@IsTest
private class NKS_BadgesControllerTest {
    @TestSetup
    static void setup() {
        UTIL_TestDataFactory.createRecord(
            new Person__c(
                Name = '12345678901',
                INT_FirstName__c = 'Harry',
                INT_LastName__c = 'Potter',
                INT_Confidential__c = 'UGRADERT'
            ),
            true
        );
        insert new Common_Code__c(
            Name = 'ENGELSK',
            CRM_Code__c = 'EN',
            CRM_Code_Set__c = 'Språk',
            CRM_UniqueKey__c = 'SpråkEN'
        );
    }

    private static Person__c person() {
        return [SELECT Id, CRM_Account__c FROM Person__c WHERE Name = '12345678901'];
    }

    @IsTest
    static void responsesContainOnlySourceFields() {
        Map<String, Object> fullmakt = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(NKS_BadgesController.getFullmaktBadges(null))
        );
        Assert.areEqual(new Set<String>{ 'active', 'history', 'errors' }, fullmakt.keySet());
        Map<String, Object> jobseeker = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(NKS_BadgesController.getArbeidssoekerBadges(null))
        );
        Assert.areEqual(new Set<String>{ 'isRegistered', 'errors' }, jobseeker.keySet());
        Map<String, Object> caseResult = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(NKS_BadgesController.getCaseBadges(null))
        );
        Assert.areEqual(new Set<String>{ 'openStoQueues', 'errors' }, caseResult.keySet());
        Map<String, Object> personResult = (Map<String, Object>) JSON.deserializeUntyped(
            JSON.serialize(NKS_BadgesController.getPersonBadges(null))
        );
        Assert.areEqual(
            new Set<String>{
                'isNavEmployee',
                'confidentialityLabel',
                'securityMeasures',
                'death',
                'deathLabel',
                'hasGuardianship',
                'guardianships',
                'languages',
                'languageLabel',
                'impairmentLabel',
                'krrLabel',
                'errors'
            },
            personResult.keySet()
        );
    }

    @IsTest
    static void reportedErrorsIncludeOperationAndExceptionMessage() {
        NKS_BadgeSourceResult result = new NKS_BadgeSourceResult();
        Test.startTest();
        result.reportError('First operation failed', new IllegalArgumentException('Invalid source data'));
        result.reportError('Second operation failed', new CalloutException('Service unavailable'));
        Test.stopTest();
        Assert.areEqual(
            new List<String>{
                'First operation failed: Invalid source data',
                'Second operation failed: Service unavailable'
            },
            result.errors
        );
    }

    @IsTest
    static void absentInputs() {
        Test.startTest();
        Assert.isFalse(NKS_BadgesController.getPersonBadges(null).isNavEmployee);
        Assert.isTrue(NKS_BadgesController.getFullmaktBadges(null).active.isEmpty());
        Assert.isFalse(NKS_BadgesController.getArbeidssoekerBadges(null).isRegistered);
        Assert.isTrue(NKS_BadgesController.getCaseBadges(null).openStoQueues.isEmpty());
        Assert.areEqual(0, Limits.getQueries());
        Assert.areEqual(0, Limits.getCallouts());
        Test.stopTest();
    }

    @IsTest
    static void personFieldsAndAccessBadges() {
        Person__c record = person();
        record.INT_IsDeceased__c = true;
        record.INT_DateOfDeath__c = Date.today().addDays(-1);
        record.INT_KRR_Reservation__c = true;
        record.INT_IsNavEmployee__c = true;
        record.INT_Confidential__c = 'FORTROLIG';
        record.INT_SpokenLanguageIntepreter__c = 'EN;AM;EN';
        update record;
        Test.startTest();
        NKS_PersonBadgeResult result = NKS_BadgesController.getPersonBadges(record.Id);
        Assert.areEqual(0, Limits.getCallouts());
        Test.stopTest();
        Assert.areEqual(0, result.errors.size(), JSON.serialize(result));
        Assert.isTrue(result.isNavEmployee);
        Assert.areEqual('Skjermet adresse - fortrolig', result.confidentialityLabel);
        Assert.areEqual(Person__c.INT_KRR_Reservation__c.getDescribe().getLabel(), result.krrLabel);
        Assert.areEqual(record.INT_DateOfDeath__c, result.death.dateOfDeath);
        Assert.areEqual(Person__c.INT_IsDeceased__c.getDescribe().getLabel(), result.deathLabel);
        Assert.areEqual(Person__c.INT_SpokenLanguageIntepreter__c.getDescribe().getLabel(), result.languageLabel);
        List<NKS_LanguageBadgeContent> languages = result.languages;
        Assert.areEqual(2, languages.size());
        Assert.areEqual('AM', languages[0].id);
        Assert.areEqual('Engelsk (EN)', languages[1].language);
    }

    @IsTest
    static void personNoBadges() {
        Test.startTest();
        NKS_PersonBadgeResult result = NKS_BadgesController.getPersonBadges(person().Id);
        Test.stopTest();
        Assert.isFalse(result.isNavEmployee);
        Assert.isNull(result.confidentialityLabel);
        Assert.isTrue(result.securityMeasures.isEmpty());
        Assert.isNull(result.death);
        Assert.isFalse(result.hasGuardianship);
        Assert.isTrue(result.guardianships.isEmpty());
        Assert.isTrue(result.languages.isEmpty());
        Assert.isNull(result.impairmentLabel);
        Assert.isNull(result.krrLabel);
        Assert.isTrue(result.errors.isEmpty(), JSON.serialize(result));
    }

    @IsTest
    static void securityCountMatchesDetails() {
        Person__c record = person();
        record.INT_SecurityMeasures__c =
            '[{"Tiltakstype":"FTUS","Beskrivelse":"Telefonisk utestengelse",' +
            '"GyldigFraOgMed":"' +
            Date.today().addDays(-30) +
            '","GyldigTilOgMed":"' +
            Date.today() +
            '"},' +
            '{"Tiltakstype":"FTUS","Beskrivelse":"Telefonisk utestengelse","GyldigFraOgMed":"' +
            Date.today().addDays(-60) +
            '","GyldigTilOgMed":"' +
            Date.today().addDays(-1) +
            '"}]';
        update record;
        Test.startTest();
        NKS_PersonBadgeResult result = NKS_BadgesController.getPersonBadges(record.Id);
        Test.stopTest();
        Assert.isTrue(result.errors.isEmpty(), JSON.serialize(result));
        Assert.areEqual(1, result.securityMeasures.size());
        Assert.isNotNull(result.securityMeasures[0].id);
        Assert.isNotNull(result.securityMeasures[0].SecurityMeasure);
        Assert.areEqual(Date.today().addDays(-30), result.securityMeasures[0].FromDate);
        Assert.areEqual(Date.today(), result.securityMeasures[0].ToDate);
    }

    @IsTest
    static void guardianshipDetails() {
        Person__c record = person();
        record.INT_GuardianshipOrFuturePowerOfAttorney__c =
            '[{"type":"voksen","embete":"Test embete",' +
            '"vergeEllerFullmektig":{"navn":{"fornavn":"Test","etternavn":"Verge"},' +
            '"motpartsPersonident":"01234567890","tjenesteomraade":[{"tjenestevirksomhet":"nav",' +
            '"tjenesteoppgave":"arbeidOgAktivitet"}]},' +
            '"folkeregistermetadata":{"gyldighetstidspunkt":"2025-01-01T12:00:00Z",' +
            '"opphoerstidspunkt":"2026-01-01T12:00:00Z"}}]';
        update record;
        Test.startTest();
        NKS_PersonBadgeResult result = NKS_BadgesController.getPersonBadges(record.Id);
        Test.stopTest();
        Assert.isTrue(result.errors.isEmpty(), JSON.serialize(result));
        Assert.isTrue(result.hasGuardianship);
        NKS_GuardianshipBadgeContent detail = result.guardianships[0];
        Assert.areEqual('0', detail.id);
        Assert.areEqual('Voksen', detail.typeLabel);
        Assert.areEqual('Test Verge - 01234567890', detail.motpartLabel);
        Assert.areEqual('Test embete', detail.embete);
        Assert.areEqual('Arbeid og aktivitet', detail.vergeEllerFullmektig.tjenesteomraadeLabel);
        Assert.areEqual(
            Datetime.newInstanceGmt(2025, 1, 1, 12, 0, 0),
            detail.folkeregistermetadata.gyldighetstidspunkt
        );
        Assert.areEqual(Datetime.newInstanceGmt(2026, 1, 1, 12, 0, 0), detail.folkeregistermetadata.opphoerstidspunkt);
    }

    @IsTest
    static void malformedGuardianshipPreservesOtherBadges() {
        Person__c record = person();
        record.INT_KRR_Reservation__c = true;
        record.INT_GuardianshipOrFuturePowerOfAttorney__c = '{bad json';
        update record;
        Test.startTest();
        NKS_PersonBadgeResult result = NKS_BadgesController.getPersonBadges(record.Id);
        Test.stopTest();
        Assert.areEqual(1, result.errors.size());
        Assert.isNotNull(result.krrLabel);
        Assert.isTrue(result.hasGuardianship);
        Assert.isTrue(result.guardianships.isEmpty());
    }

    @IsTest
    static void wrongRecordTypesReportErrors() {
        Id accountId = person().CRM_Account__c;
        Test.startTest();
        Assert.areEqual(1, NKS_BadgesController.getPersonBadges(accountId).errors.size());
        Assert.areEqual(1, NKS_BadgesController.getFullmaktBadges(accountId).errors.size());
        Assert.areEqual(1, NKS_BadgesController.getCaseBadges(accountId).errors.size());
        Test.stopTest();
    }

    private static User minimumAccessUser(String usernamePrefix) {
        return new User(
            ProfileId = [SELECT Id FROM Profile WHERE Name = 'Minimum Access - Salesforce' LIMIT 1]
            .Id,
            Username = usernamePrefix + UserInfo.getOrganizationId() + '@example.com',
            Email = 'badge-test@example.com',
            LastName = 'Badge Test',
            Alias = 'badge',
            TimeZoneSidKey = 'Europe/Oslo',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
    }

    @IsTest
    static void userModeDeniesUnprivilegedQueriesAndApiCalls() {
        Id personId = person().Id;
        User restricted = minimumAccessUser('badge-test-');
        Test.startTest();
        System.runAs(restricted) {
            NKS_PersonBadgeResult personResult = NKS_BadgesController.getPersonBadges(personId);
            NKS_FullmaktBadgeResult fullmaktResult = NKS_BadgesController.getFullmaktBadges(personId);
            NKS_ArbeidssoekerBadgeResult jobResult = NKS_BadgesController.getArbeidssoekerBadges('12345678901');
            Assert.isTrue(personResult.securityMeasures.isEmpty());
            Assert.isNull(personResult.death);
            Assert.isTrue(fullmaktResult.active.isEmpty());
            Assert.isFalse(jobResult.isRegistered);
            Assert.areEqual(1, personResult.errors.size());
            Assert.areEqual(1, fullmaktResult.errors.size());
            Assert.areEqual(1, jobResult.errors.size());
            Assert.areEqual(0, Limits.getCallouts(), 'No API data without permission to read the person');
        }
        Test.stopTest();
    }

    @IsTest
    static void activeFullmaktDatesAndAreas() {
        List<NKS_FullmaktController.Fullmakt> records = new List<NKS_FullmaktController.Fullmakt>();
        for (Integer i = 0; i < 4; i++) {
            NKS_FullmaktController.Fullmakt record = new NKS_FullmaktController.Fullmakt();
            record.fullmaktId = 'fullmakt-' + i;
            record.fullmektig = '12345678901';
            record.gyldigFraOgMed = i == 1 ? Date.today().addDays(1) : Date.today();
            record.gyldigTilOgMed = i == 2 ? Date.today().addDays(-1) : Date.today();
            record.leserettigheter = new List<String>{ 'DAG', 'PEN' };
            record.skriverettigheter = i == 3 ? new List<String>() : new List<String>{ 'DAG' };
            record.endringslogg = new List<NKS_FullmaktController.Endring>();
            records.add(record);
        }
        Test.setMock(HttpCalloutMock.class, new SingleRequestMock(200, 'OK', JSON.serialize(records), null));
        Test.startTest();
        NKS_FullmaktBadgeResult result = NKS_BadgesController.getFullmaktBadges(person().Id);
        Assert.areEqual(1, Limits.getCallouts(), 'Active and history share one API call');
        Test.stopTest();
        Assert.isTrue(result.errors.isEmpty(), JSON.serialize(result));
        Assert.areEqual(3, result.active.size(), 'End dates do not override the latest event status');
        NKS_FullmaktController.FullmaktVisning content = result.active[0];
        Assert.areEqual('fullmakt-0', content.id);
        Assert.areEqual('Harry Potter', content.navn);
        Assert.areEqual('Harry Potter - 12345678901', content.fullmektigLabel);
        Assert.areEqual('12345678901', content.fullmektig);
        Assert.areEqual(Date.today(), content.gyldigFraOgMed);
        Assert.areEqual(Date.today(), content.gyldigTilOgMed);
        Assert.areEqual(2, content.omraader.size());
        Assert.areEqual('Arbeid', content.omraader[0].themeGroup);
        Assert.areEqual('DAG', content.omraader[0].temaString);
        Assert.areEqual('Pensjon', content.omraader[1].themeGroup);
        Assert.areEqual('PEN', content.omraader[1].temaString);
        Assert.areEqual('fullmakt-2', result.active[1].id);
        Assert.areEqual('fullmakt-3', result.active[2].id);
    }

    @IsTest
    static void latestUserTerminationIsHistoricalWithoutEndDate() {
        String history =
            '[{"fullmektig":"12345678901","gyldigFraOgMed":"2020-01-01",' +
            '"leserettigheter":[],"skriverettigheter":[],"endringslogg":[]},' +
            '{"fullmektig":"12345678901","gyldigFraOgMed":"2020-01-01",' +
            '"leserettigheter":["DAG"],"skriverettigheter":["DAG"],"endringslogg":[' +
            '{"endringId":2,"registrert":"2024-01-01T00:00:00Z","hendelse":"OPPHOER_AV_BRUKER",' +
            '"leserettigheter":["DAG"],"skriverettigheter":["DAG"]},' +
            '{"endringId":1,"registrert":"2020-01-01T00:00:00Z","hendelse":"OPPRETTELSE_AV_BRUKER",' +
            '"leserettigheter":["DAG"],"skriverettigheter":["DAG"]}]}]';
        Test.setMock(HttpCalloutMock.class, new SingleRequestMock(200, 'OK', history, null));
        Test.startTest();
        NKS_FullmaktBadgeResult result = NKS_BadgesController.getFullmaktBadges(person().Id);
        Test.stopTest();
        Assert.isTrue(result.errors.isEmpty(), JSON.serialize(result));
        Assert.isTrue(result.active.isEmpty());
        Assert.areEqual(1, result.history.size());
        Assert.areEqual('Avsluttet', result.history[0].status);
        Assert.areEqual('01.01.2020- Tidsubegrenset', result.history[0].periode);
        Assert.isNotNull(result.history[0].navn);
        Assert.isNotNull(result.history[0].omraader);
    }

    @IsTest
    static void fullmaktBadges() {
        ApiMock.setTestMock('GET_ALL_FULLMAKTSGIVER', 200, 'OK');
        Test.startTest();
        NKS_FullmaktBadgeResult result = NKS_BadgesController.getFullmaktBadges(person().Id);
        Test.stopTest();
        Assert.isTrue(result.errors.isEmpty(), JSON.serialize(result));
        Assert.isFalse(result.active.isEmpty());
        Assert.isFalse(result.history.isEmpty());
        Set<String> activeIds = new Set<String>();
        for (NKS_FullmaktController.FullmaktVisning content : result.active) {
            Assert.isNotNull(content.id);
            Assert.isFalse(activeIds.contains(content.id));
            activeIds.add(content.id);
        }
        Set<String> historyIds = new Set<String>();
        for (NKS_FullmaktController.FullmaktVisning content : result.history) {
            Assert.isNotNull(content.id);
            Assert.isFalse(historyIds.contains(content.id));
            historyIds.add(content.id);
        }
    }

    @IsTest
    static void historyShowsOnlyThreeMostRecentFullmakter() {
        Test.setMock(
            HttpCalloutMock.class,
            new SingleRequestMock(200, 'OK', NKS_FullmaktControllerTest.historicalFullmakterBody(), null)
        );
        Test.startTest();
        NKS_FullmaktBadgeResult result = NKS_BadgesController.getFullmaktBadges(person().Id);
        Assert.areEqual(1, Limits.getCallouts());
        Test.stopTest();
        Assert.isTrue(result.errors.isEmpty(), JSON.serialize(result));
        Assert.areEqual(3, result.history.size());
        Assert.areEqual('expired-0', result.history[0].fullmektigLabel);
        Assert.areEqual('expired-2', result.history[2].fullmektigLabel);
        Assert.areEqual('0', result.history[0].id);
        Assert.areEqual('2', result.history[2].id);
    }

    @IsTest
    static void fullmaktFailureReportsSharedError() {
        ApiMock.setTestMock('GET_ALL_FULLMAKTSGIVER', 500, 'Internal Server Error');
        Test.startTest();
        NKS_FullmaktBadgeResult result = NKS_BadgesController.getFullmaktBadges(person().Id);
        Test.stopTest();
        Assert.areEqual(1, result.errors.size());
        Assert.areEqual('Kunne ikke hente fullmakter: Fullmakt-API: HTTP 500', result.errors[0]);
        Assert.isTrue(result.active.isEmpty());
        Assert.isTrue(result.history.isEmpty());
    }

    @IsTest
    static void invalidFullmaktResponseReportsError() {
        Test.setMock(HttpCalloutMock.class, new SingleRequestMock(200, 'OK', 'null', null));
        Test.startTest();
        NKS_FullmaktBadgeResult result = NKS_BadgesController.getFullmaktBadges(person().Id);
        Test.stopTest();
        Assert.areEqual(1, result.errors.size());
        Assert.areEqual('Kunne ikke hente fullmakter: Ugyldig fullmaktssvar', result.errors[0]);
        Assert.isTrue(result.active.isEmpty());
        Assert.isTrue(result.history.isEmpty());
    }

    @IsTest
    static void arbeidssoekerActiveAndEnded() {
        Test.setMock(HttpCalloutMock.class, new ResponseMock('[{"avsluttet":null},{"avsluttet":null}]', 200));
        Test.startTest();
        NKS_ArbeidssoekerBadgeResult active = NKS_BadgesController.getArbeidssoekerBadges('12345678901');
        Test.setMock(
            HttpCalloutMock.class,
            new ResponseMock('[{"avsluttet":{"tidspunkt":"2025-01-01T12:00:00Z"}}]', 200)
        );
        NKS_ArbeidssoekerBadgeResult ended = NKS_BadgesController.getArbeidssoekerBadges('12345678901');
        Test.stopTest();
        Assert.isTrue(active.errors.isEmpty(), JSON.serialize(active));
        Assert.isTrue(active.isRegistered);
        Assert.isTrue(ended.errors.isEmpty(), JSON.serialize(ended));
        Assert.isFalse(ended.isRegistered);
    }

    @IsTest
    static void arbeidssoekerInvalidResponse() {
        Test.setMock(HttpCalloutMock.class, new ResponseMock('null', 200));
        Test.startTest();
        NKS_ArbeidssoekerBadgeResult result = NKS_BadgesController.getArbeidssoekerBadges('12345678901');
        Test.stopTest();
        Assert.areEqual(1, result.errors.size());
        Assert.isFalse(result.isRegistered);
    }

    @IsTest
    static void routingLookupsWorkWithoutRoutingObjectAccess() {
        Id accountId = person().CRM_Account__c;
        Id routingId = Id.valueOf(PendingServiceRouting.SObjectType.getDescribe().getKeyPrefix() + '000000000001');
        User restricted = minimumAccessUser('sto-routing-test-');
        NKS_StoBadgeService.RoutingSelector routing = new NKS_StoBadgeService.RoutingSelector();

        System.runAs(restricted) {
            Assert.isFalse(
                PendingServiceRouting.SObjectType.getDescribe().isAccessible() &&
                ServiceResourceSkill.SObjectType.getDescribe().isAccessible() &&
                SkillRequirement.SObjectType.getDescribe().isAccessible(),
                'The test user must lack read access to at least one routing object'
            );
            Test.startTest();
            Assert.isTrue(routing.findPendingRoutings(accountId).isEmpty());
            Assert.isTrue(routing.findCurrentUserSkills(new Set<String>{ 'STO' }).isEmpty());
            Assert.isTrue(routing.findSkillRequirements(new Set<Id>{ routingId }).isEmpty());
            Test.stopTest();
        }
    }

    @IsTest
    static void noRoutingSkills() {
        Case record = (Case) UTIL_TestDataFactory.createRecord(
            new Case(AccountId = person().CRM_Account__c, STO_Category__c = 'Arbeid', Status = 'New'),
            true
        );
        Test.startTest();
        NKS_CaseBadgeResult result = NKS_BadgesController.getCaseBadges(record.Id);
        Test.stopTest();
        Assert.isTrue(result.openStoQueues.isEmpty());
        Assert.isTrue(result.errors.isEmpty(), JSON.serialize(result));
    }

    @IsTest
    static void routingSkillsAndEligibleThreads() {
        Case record = (Case) UTIL_TestDataFactory.createRecord(
            new Case(AccountId = person().CRM_Account__c, STO_Category__c = 'Arbeid', Status = 'New'),
            true
        );
        Thread__c thread = new Thread__c(
            CRM_Account__c = record.AccountId,
            CRM_Case__c = record.Id,
            STO_Category__c = 'Arbeid'
        );
        insert thread;
        NKS_StoBadgeService.selector = new RoutingMock(record.Id, record.AccountId, false);
        Test.startTest();
        NKS_CaseBadgeResult result = NKS_BadgesController.getCaseBadges(record.Id);
        Test.stopTest();
        Assert.isTrue(result.errors.isEmpty(), JSON.serialize(result));
        Assert.areEqual(1, result.openStoQueues.size());
        Assert.areEqual(thread.Id, result.openStoQueues[0].threadList[0].Id);
    }

    @IsTest
    static void missingSpecialSkillsExcludeRouting() {
        Case record = (Case) UTIL_TestDataFactory.createRecord(
            new Case(AccountId = person().CRM_Account__c, STO_Category__c = 'Arbeid', Status = 'New'),
            true
        );
        insert new Thread__c(CRM_Account__c = record.AccountId, CRM_Case__c = record.Id, STO_Category__c = 'Arbeid');
        NKS_StoBadgeService.selector = new RoutingMock(record.Id, record.AccountId, true);
        Test.startTest();
        NKS_CaseBadgeResult result = NKS_BadgesController.getCaseBadges(record.Id);
        Test.stopTest();
        Assert.isTrue(result.errors.isEmpty(), JSON.serialize(result));
        Assert.isTrue(result.openStoQueues.isEmpty());
    }

    @IsTest
    static void noPendingRoutingSkipsSkillLookup() {
        Case record = (Case) UTIL_TestDataFactory.createRecord(
            new Case(AccountId = person().CRM_Account__c, STO_Category__c = 'Arbeid', Status = 'New'),
            true
        );
        RoutingMock routing = new RoutingMock(record.Id, record.AccountId, false);
        routing.hasPendingWork = false;
        NKS_StoBadgeService.selector = routing;
        Test.startTest();
        NKS_CaseBadgeResult result = NKS_BadgesController.getCaseBadges(record.Id);
        Integer queryCount = Limits.getQueries();
        Test.stopTest();
        Assert.isTrue(result.errors.isEmpty(), JSON.serialize(result));
        Assert.isTrue(result.openStoQueues.isEmpty());
        Assert.areEqual(1, queryCount);
    }

    @IsTest
    static void missingThemeSkillExcludesRouting() {
        Case record = (Case) UTIL_TestDataFactory.createRecord(
            new Case(AccountId = person().CRM_Account__c, STO_Category__c = 'Familie', Status = 'New'),
            true
        );
        insert new Thread__c(CRM_Account__c = record.AccountId, CRM_Case__c = record.Id, STO_Category__c = 'Familie');
        RoutingMock routing = new RoutingMock(record.Id, record.AccountId, false);
        routing.hasMatchingTheme = false;
        NKS_StoBadgeService.selector = routing;
        Test.startTest();
        NKS_CaseBadgeResult result = NKS_BadgesController.getCaseBadges(record.Id);
        Test.stopTest();
        Assert.isTrue(result.errors.isEmpty(), JSON.serialize(result));
        Assert.isTrue(result.openStoQueues.isEmpty());
    }

    private class RoutingMock extends NKS_StoBadgeService.RoutingSelector {
        private Id caseId;
        private Id accountId;
        private Boolean exclude;
        private Boolean hasPendingWork = true;
        private Boolean hasMatchingTheme = true;
        private Id themeId = Id.valueOf(Skill.SObjectType.getDescribe().getKeyPrefix() + '000000000001');
        private Id specialId = Id.valueOf(Skill.SObjectType.getDescribe().getKeyPrefix() + '000000000002');
        private Id otherThemeId = Id.valueOf(Skill.SObjectType.getDescribe().getKeyPrefix() + '000000000003');
        private Id routingId = Id.valueOf(
            PendingServiceRouting.SObjectType.getDescribe().getKeyPrefix() + '000000000001'
        );

        RoutingMock(Id caseId, Id accountId, Boolean exclude) {
            this.caseId = caseId;
            this.accountId = accountId;
            this.exclude = exclude;
        }

        public override List<ServiceResourceSkill> findCurrentUserSkills(Set<String> skillDeveloperNames) {
            Assert.isTrue(hasPendingWork, 'Skills should not be queried when there is no pending work');
            List<ServiceResourceSkill> skills = new List<ServiceResourceSkill>{
                new ServiceResourceSkill(SkillId = themeId, Skill = new Skill(DeveloperName = 'Arbeid'))
            };
            if (!exclude) {
                skills.add(new ServiceResourceSkill(SkillId = specialId, Skill = new Skill(DeveloperName = 'STO')));
            }
            return skills;
        }

        public override List<SkillRequirement> findSkillRequirements(Set<Id> pendingRoutingIds) {
            Assert.areEqual(new Set<Id>{ routingId }, pendingRoutingIds);
            return new List<SkillRequirement>{
                new SkillRequirement(
                    SkillId = hasMatchingTheme ? themeId : otherThemeId,
                    Skill = new Skill(DeveloperName = hasMatchingTheme ? 'Arbeid' : 'Familie'),
                    RelatedRecordId = routingId
                ),
                new SkillRequirement(
                    SkillId = specialId,
                    Skill = new Skill(DeveloperName = 'STO'),
                    RelatedRecordId = routingId
                )
            };
        }

        public override List<PendingServiceRouting> findPendingRoutings(Id accountId) {
            Assert.areEqual(this.accountId, accountId);
            return hasPendingWork
                ? new List<PendingServiceRouting>{ new PendingServiceRouting(Id = routingId, WorkItemId = caseId) }
                : new List<PendingServiceRouting>();
        }
    }

    @IsTest
    static void stoDetailsKeepRecordIds() {
        NKS_CaseBadgeResult result = new NKS_CaseBadgeResult();
        Thread__c thread = new Thread__c(
            Id = fakeThreadId(),
            STO_Category__c = 'Arbeid',
            CRM_Latest_Message_Datetime__c = Datetime.now()
        );
        NKS_StoBadgeService.appendCategoryGroups(new List<Thread__c>{ thread }, result);
        NKS_OpenStoBadgeContent content = result.openStoQueues[0];
        Assert.areEqual('openSTO', content.id);
        Assert.areEqual('Arbeid', content.queue);
        Assert.areEqual(1, content.threadSize);
        Assert.areEqual(thread.Id, content.threadList[0].Id);
        Assert.areEqual(thread.STO_Category__c, content.threadList[0].STO_Category__c);
        Assert.areEqual(thread.CRM_Latest_Message_Datetime__c, content.threadList[0].CRM_Latest_Message_Datetime__c);
    }

    @IsTest
    static void stoDetailsAreGroupedByCategory() {
        NKS_CaseBadgeResult result = new NKS_CaseBadgeResult();
        Thread__c workThread = new Thread__c(STO_Category__c = 'Arbeid');
        Thread__c familyThread = new Thread__c(STO_Category__c = 'Familie');
        Thread__c anotherWorkThread = new Thread__c(STO_Category__c = 'Arbeid');

        NKS_StoBadgeService.appendCategoryGroups(
            new List<Thread__c>{ familyThread, anotherWorkThread, workThread },
            result
        );

        Assert.areEqual(2, result.openStoQueues.size());
        Assert.areEqual('Arbeid', result.openStoQueues[0].queue);
        Assert.areEqual(2, result.openStoQueues[0].threadSize);
        Assert.areEqual(2, result.openStoQueues[0].threadList.size());
        Assert.areEqual('Familie', result.openStoQueues[1].queue);
        Assert.areEqual(1, result.openStoQueues[1].threadSize);
        Assert.areEqual('Familie', result.openStoQueues[1].threadList[0].STO_Category__c);
    }

    private static Id fakeThreadId() {
        return Id.valueOf(Thread__c.SObjectType.getDescribe().getKeyPrefix() + '000000000001');
    }

    private class ResponseMock implements HttpCalloutMock {
        private String body;
        private Integer status;
        ResponseMock(String body, Integer status) {
            this.body = body;
            this.status = status;
        }
        public HttpResponse respond(HttpRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(status);
            response.setBody(body);
            return response;
        }
    }
}

@IsTest
public with sharing class NKS_FullmaktControllerTest {
    @TestSetup
    static void makeData() {
        Person__c p1 = (Person__c) UTIL_TestDataFactory.createRecord(
            new Person__c(
                Name = '01234567890',
                INT_FirstName__c = 'Fullmaktsgiver',
                INT_LastName__c = 'McFullmaktsen',
                INT_Confidential__c = 'UGRADERT'
            ),
            true
        );
        Common_Code__c cCode = (Common_Code__c) UTIL_TestDataFactory.createRecord(
            new Common_Code__c(Name = 'Test ccode', CRM_Code_Set__c = 'Tema', CRM_Code__c = 'ARP'),
            true
        );
    }

    @IsTest
    static void getAllFullmakterTest() {
        ApiMock.setTestMock('GET_ALL_FULLMAKTSGIVER', 200, 'OK');

        Test.startTest();
        NKS_FullmaktController.Fullmakter fullmakter = NKS_FullmaktController.getAllFullmakter('01234567890');
        Assert.areEqual(1, Limits.getCallouts(), 'Active and history share one API call');
        Test.stopTest();

        Assert.isNotNull(fullmakter);
        Assert.areEqual(1, fullmakter.active.size());
        Assert.areEqual(2, fullmakter.history.size());
        Assert.areEqual('Aktiv', fullmakter.active[0].status);
        Assert.isFalse(fullmakter.active[0].opphoert);
        Map<String, String> historyStatuses = new Map<String, String>();
        for (NKS_FullmaktController.FullmaktVisning fullmakt : fullmakter.history) {
            historyStatuses.put(fullmakt.id, fullmakt.status);
            Assert.isTrue(fullmakt.opphoert);
            Assert.areEqual(Date.newInstance(2024, 6, 17), fullmakt.gyldigFraOgMed);
            Assert.areEqual('12345678910', fullmakt.fullmektig);
        }
        Assert.areEqual('Utløpt', historyStatuses.get('3fa85f24-5717-4562-b3fc-2c963f66afa7'));
        Assert.areEqual('Avsluttet', historyStatuses.get('3fa85f24-5717-4562-b3fc-2c963f66afa8'));
        Assert.isNull(fullmakter.active[0].navn);
        Assert.areEqual('12345678910', fullmakter.active[0].fullmektigLabel);
        Assert.areEqual('17.06.2024-17.06.2125', fullmakter.active[0].periode);
        Assert.areEqual('3fa85f24-5717-4562-b3fc-2c963f66afa6', fullmakter.active[0].id);
    }

    @IsTest
    static void configuredMockHasValidRightsAndCreationBeforeTermination() {
        ApiMock.setTestMock('GET_ALL_FULLMAKTSGIVER', 200, 'OK');
        Test.startTest();
        HttpResponse response = FullmaktService.getAllFullmakter('01234567890');
        Test.stopTest();
        List<NKS_FullmaktController.Fullmakt> fullmakter = (List<NKS_FullmaktController.Fullmakt>) JSON.deserialize(
            response.getBody(),
            List<NKS_FullmaktController.Fullmakt>.class
        );
        for (NKS_FullmaktController.Fullmakt fullmakt : fullmakter) {
            assertWriteRightsIncludedInReadRights(fullmakt);
            for (NKS_FullmaktController.Endring change : fullmakt.endringslogg) {
                assertWriteRightsIncludedInReadRights(change);
                if (change.hendelse == 'OPPHOER_AV_BRUKER' || change.hendelse == 'OPPHOER_AV_NAV') {
                    Boolean hasEarlierCreation = false;
                    for (NKS_FullmaktController.Endring candidate : fullmakt.endringslogg) {
                        if (candidate.hendelse == 'OPPRETTELSE_AV_BRUKER' && candidate.registrert < change.registrert) {
                            hasEarlierCreation = true;
                            break;
                        }
                    }
                    Assert.isTrue(hasEarlierCreation, 'Termination must follow creation: ' + fullmakt.fullmaktId);
                }
            }
        }
    }

    private static void assertWriteRightsIncludedInReadRights(NKS_FullmaktController.FullmaktRettigheter rights) {
        Assert.isTrue(
            new Set<String>(rights.leserettigheter).containsAll(rights.skriverettigheter),
            'Every write-right code must also be a read-right code'
        );
    }

    private static NKS_FullmaktController.Endring creationChange(
        NKS_FullmaktController.Fullmakt fullmakt,
        Datetime registered
    ) {
        NKS_FullmaktController.Endring creation = new NKS_FullmaktController.Endring();
        creation.endringId = 0;
        creation.registrert = registered;
        creation.hendelse = 'OPPRETTELSE_AV_BRUKER';
        creation.gyldigFraOgMed = fullmakt.gyldigFraOgMed;
        creation.gyldigTilOgMed = fullmakt.gyldigTilOgMed;
        creation.leserettigheter = fullmakt.leserettigheter;
        creation.skriverettigheter = fullmakt.skriverettigheter;
        return creation;
    }

    @IsTest
    static void testGetAllFullmakterErrorHandling() {
        ApiMock.setTestMock('GET_ALL_FULLMAKTSGIVER', 500, 'Internal Server Error');

        Test.startTest();
        try {
            NKS_FullmaktController.getAllFullmakter('01234567890');
            Assert.fail('Expected API failure to throw');
        } catch (NKS_FullmaktController.FullmaktException error) {
            Assert.isTrue(error.getMessage().contains('HTTP 500'));
        }
        Test.stopTest();
    }

    @IsTest
    static void emptyFullmakter() {
        Test.setMock(HttpCalloutMock.class, new SingleRequestMock(200, 'OK', '[]', null));
        Test.startTest();
        NKS_FullmaktController.Fullmakter fullmakter = NKS_FullmaktController.getAllFullmakter('01234567890');
        Test.stopTest();
        Assert.isTrue(fullmakter.history.isEmpty());
        Assert.isTrue(fullmakter.active.isEmpty());
    }

    @IsTest
    static void nullFullmakterReportsError() {
        Test.setMock(HttpCalloutMock.class, new SingleRequestMock(200, 'OK', 'null', null));
        Test.startTest();
        try {
            NKS_FullmaktController.getAllFullmakter('01234567890');
            Assert.fail('Expected invalid response to throw');
        } catch (NKS_FullmaktController.FullmaktException error) {
            Assert.isTrue(error.getMessage().contains('Ugyldig fullmaktssvar'));
        }
        Test.stopTest();
    }

    @IsTest
    static void getOmraadeListsByThemeGroup() {
        Test.setMock(HttpCalloutMock.class, new SingleRequestMock(200, 'OK', fullmakterBody(), null));

        List<NKS_FullmaktController.OmraadeGroup> expectedOmraadeGroup = new List<NKS_FullmaktController.OmraadeGroup>{
            new NKS_FullmaktController.OmraadeGroup('Arbeid', new List<String>{ 'Gjelder alle ytelser' }),
            new NKS_FullmaktController.OmraadeGroup('Helse', new List<String>{ 'SYK', 'SYM', 'UFO' })
        };

        String expectedPeriode = '31.05.2024-01.06.2024';

        Test.startTest();
        NKS_FullmaktController.Fullmakter fullmakter = NKS_FullmaktController.getAllFullmakter('01234567890');
        Test.stopTest();

        Assert.areEqual(JSON.serialize(expectedOmraadeGroup), JSON.serialize(fullmakter.history[0].omraader));
        Assert.areEqual(JSON.serialize(expectedOmraadeGroup), JSON.serialize(fullmakter.active[0].omraader));
        Assert.areEqual(expectedPeriode, fullmakter.history[0].periode);
    }

    @IsTest
    static void historyReturnsAllFullmakterOrderedByLatestChange() {
        Test.setMock(HttpCalloutMock.class, new SingleRequestMock(200, 'OK', historicalFullmakterBody(), null));
        Test.startTest();
        NKS_FullmaktController.Fullmakter result = NKS_FullmaktController.getAllFullmakter('01234567890');
        Test.stopTest();
        Assert.isTrue(result.active.isEmpty());
        Assert.areEqual(5, result.history.size());
        Assert.areEqual('expired-0', result.history[0].fullmektig);
        Assert.areEqual('expired-1', result.history[1].fullmektig);
        Assert.areEqual('expired-4', result.history[4].fullmektig);
        Assert.areEqual('Utløpt', result.history[0].status);
        Assert.areEqual('Andre områder', result.history[0].omraader[0].themeGroup);
        Assert.areEqual('Test ccode', result.history[0].omraader[0].temaString);
    }

    @IsTest
    static void latestOpphoerDeterminesStatusRegardlessOfEndDate() {
        List<NKS_FullmaktController.Fullmakt> records = new List<NKS_FullmaktController.Fullmakt>();
        List<String> events = new List<String>{
            'OPPRETTELSE_AV_BRUKER',
            'ENDRING_AV_BRUKER',
            'OPPHOER_AV_NAV',
            'OPPHOER_AV_BRUKER'
        };
        for (Integer i = 0; i < events.size(); i++) {
            NKS_FullmaktController.Fullmakt record = new NKS_FullmaktController.Fullmakt();
            record.fullmaktId = String.valueOf(i);
            record.fullmektig = '12345678901';
            record.gyldigFraOgMed = i == 1 ? Date.newInstance(2024, 1, 1) : Date.today().addDays(-10);
            record.gyldigTilOgMed = i == 1
                ? Date.newInstance(2024, 1, 2)
                : (i == 2 ? null : Date.today().addDays(i == 3 ? 1 : 0));
            record.leserettigheter = new List<String>{ 'DAG' };
            record.skriverettigheter = new List<String>{ 'DAG' };
            record.endringslogg = new List<NKS_FullmaktController.Endring>();
            NKS_FullmaktController.Endring change = new NKS_FullmaktController.Endring();
            change.endringId = 1;
            change.registrert = Datetime.now();
            change.hendelse = events[i];
            if (i > 0) {
                record.endringslogg.add(creationChange(record, change.registrert.addDays(-1)));
            }
            record.endringslogg.add(change);
            records.add(record);
        }
        Test.setMock(HttpCalloutMock.class, new SingleRequestMock(200, 'OK', JSON.serialize(records), null));
        Test.startTest();
        NKS_FullmaktController.Fullmakter result = NKS_FullmaktController.getAllFullmakter('01234567890');
        Test.stopTest();
        Assert.areEqual(2, result.active.size());
        Set<String> activeIds = new Set<String>();
        for (NKS_FullmaktController.FullmaktVisning fullmakt : result.active) {
            activeIds.add(fullmakt.id);
            Assert.areEqual('Aktiv', fullmakt.status);
            Assert.isFalse(fullmakt.opphoert);
        }
        Assert.areEqual(new Set<String>{ '0', '1' }, activeIds);
        Assert.areEqual(2, result.history.size());
        Map<String, NKS_FullmaktController.FullmaktVisning> historyById =
            new Map<String, NKS_FullmaktController.FullmaktVisning>();
        for (NKS_FullmaktController.FullmaktVisning fullmakt : result.history) {
            historyById.put(fullmakt.id, fullmakt);
            Assert.isTrue(fullmakt.opphoert);
        }
        Assert.areEqual('Utløpt', historyById.get('2').status);
        Assert.areEqual('Avsluttet', historyById.get('3').status);
        Assert.isNull(historyById.get('2').gyldigTilOgMed);
    }

    @IsTest
    static void statusUsesLatestOpphoerTimestampThenChangeIdIgnoringOtherEvents() {
        List<NKS_FullmaktController.Fullmakt> records = new List<NKS_FullmaktController.Fullmakt>();
        List<String> opphoerEvents = new List<String>{ 'OPPHOER_AV_NAV', 'OPPHOER_AV_BRUKER' };
        for (Integer i = 0; i < opphoerEvents.size(); i++) {
            NKS_FullmaktController.Fullmakt record = new NKS_FullmaktController.Fullmakt();
            record.fullmaktId = String.valueOf(i);
            record.fullmektig = '12345678901';
            record.gyldigFraOgMed = Date.today().addDays(-10);
            record.gyldigTilOgMed = Date.today().addDays(-1);
            record.leserettigheter = new List<String>{ 'DAG' };
            NKS_FullmaktController.Endring latestOpphoer = new NKS_FullmaktController.Endring();
            latestOpphoer.endringId = 2;
            latestOpphoer.registrert = Datetime.newInstanceGMT(2024, 1, 2, 0, 0, 0);
            latestOpphoer.hendelse = opphoerEvents[i];
            NKS_FullmaktController.Endring tiedOpphoer = new NKS_FullmaktController.Endring();
            tiedOpphoer.endringId = 1;
            tiedOpphoer.registrert = latestOpphoer.registrert;
            tiedOpphoer.hendelse = 'OPPHOER_AV_BRUKER';
            NKS_FullmaktController.Endring olderOpphoer = new NKS_FullmaktController.Endring();
            olderOpphoer.endringId = 3;
            olderOpphoer.registrert = latestOpphoer.registrert.addDays(-1);
            olderOpphoer.hendelse = 'OPPHOER_AV_NAV';
            NKS_FullmaktController.Endring laterChange = new NKS_FullmaktController.Endring();
            laterChange.endringId = 4;
            laterChange.registrert = latestOpphoer.registrert.addDays(1);
            laterChange.hendelse = 'ENDRING_AV_BRUKER';
            record.endringslogg = new List<NKS_FullmaktController.Endring>{
                laterChange,
                tiedOpphoer,
                latestOpphoer,
                olderOpphoer,
                creationChange(record, olderOpphoer.registrert.addDays(-1))
            };
            records.add(record);
        }
        Test.setMock(HttpCalloutMock.class, new SingleRequestMock(200, 'OK', JSON.serialize(records), null));
        Test.startTest();
        NKS_FullmaktController.Fullmakter result = NKS_FullmaktController.getAllFullmakter('01234567890');
        Test.stopTest();
        Assert.isTrue(result.active.isEmpty());
        Assert.areEqual(2, result.history.size());
        Map<String, String> statuses = new Map<String, String>();
        for (NKS_FullmaktController.FullmaktVisning item : result.history) {
            statuses.put(item.id, item.status);
        }
        Assert.areEqual('Utløpt', statuses.get('0'));
        Assert.areEqual('Avsluttet', statuses.get('1'));
    }

    @IsTest
    static void allActiveFullmakterAreReturnedAndFutureFullmakterAreIgnoredWithoutLogs() {
        List<NKS_FullmaktController.Fullmakt> records = new List<NKS_FullmaktController.Fullmakt>();
        for (Integer i = 0; i < 6; i++) {
            NKS_FullmaktController.Fullmakt record = new NKS_FullmaktController.Fullmakt();
            record.fullmaktId = String.valueOf(i);
            record.fullmektig = '12345678901';
            record.gyldigFraOgMed = i < 4 ? Date.today() : Date.today().addDays(1);
            record.gyldigTilOgMed = i == 5 ? Date.today().addDays(-1) : null;
            record.leserettigheter = new List<String>{ 'DAG' };
            records.add(record);
        }
        Test.setMock(HttpCalloutMock.class, new SingleRequestMock(200, 'OK', JSON.serialize(records), null));
        Test.startTest();
        NKS_FullmaktController.Fullmakter result = NKS_FullmaktController.getAllFullmakter('01234567890');
        Test.stopTest();
        Assert.areEqual(4, result.active.size(), 'Active fullmakter are not capped at three');
        Set<String> activeIds = new Set<String>();
        for (NKS_FullmaktController.FullmaktVisning item : result.active) {
            activeIds.add(item.id);
            Assert.areEqual('Aktiv', item.status);
        }
        Assert.areEqual(new Set<String>{ '0', '1', '2', '3' }, activeIds);
        Assert.isTrue(result.history.isEmpty(), 'Future start dates are ignored even with an expired end date');
    }

    @IsTest
    static void readRightsDetermineActiveAndHistoryRegardlessOfWriteRights() {
        List<NKS_FullmaktController.Fullmakt> records = new List<NKS_FullmaktController.Fullmakt>();
        for (Integer i = 0; i < 6; i++) {
            NKS_FullmaktController.Fullmakt record = new NKS_FullmaktController.Fullmakt();
            record.fullmaktId = 'fullmakt-' + i;
            record.fullmektig = '12345678901';
            record.gyldigFraOgMed = Date.today().addDays(-10);
            record.gyldigTilOgMed = i < 2 || i == 4 ? Date.today() : Date.today().addDays(-1);
            record.leserettigheter = i < 4 ? new List<String>{ 'DAG', 'PEN', 'NEW', 'ARP' } : new List<String>();
            record.skriverettigheter = i == 0 || i == 2 ? new List<String>{ 'DAG' } : new List<String>();
            record.endringslogg = new List<NKS_FullmaktController.Endring>();
            if (i == 2 || i == 3) {
                NKS_FullmaktController.Endring change = new NKS_FullmaktController.Endring();
                change.endringId = i;
                change.registrert = Datetime.now();
                change.hendelse = 'OPPHOER_AV_NAV';
                record.endringslogg.add(creationChange(record, change.registrert.addDays(-1)));
                record.endringslogg.add(change);
            }
            records.add(record);
        }
        Test.setMock(HttpCalloutMock.class, new SingleRequestMock(200, 'OK', JSON.serialize(records), null));
        Test.startTest();
        NKS_FullmaktController.Fullmakter result = NKS_FullmaktController.getAllFullmakter('01234567890');
        Test.stopTest();

        Assert.areEqual(2, result.active.size());
        Assert.areEqual(2, result.history.size());
        Set<String> activeIds = new Set<String>();
        Set<String> historyIds = new Set<String>();
        for (NKS_FullmaktController.FullmaktVisning item : result.active) {
            activeIds.add(item.id);
        }
        for (NKS_FullmaktController.FullmaktVisning item : result.history) {
            historyIds.add(item.id);
        }
        Assert.areEqual(new Set<String>{ 'fullmakt-0', 'fullmakt-1' }, activeIds);
        Assert.areEqual(new Set<String>{ 'fullmakt-2', 'fullmakt-3' }, historyIds);
        List<NKS_FullmaktController.FullmaktVisning> displayed = new List<NKS_FullmaktController.FullmaktVisning>();
        displayed.addAll(result.active);
        displayed.addAll(result.history);
        for (NKS_FullmaktController.FullmaktVisning item : displayed) {
            Assert.areEqual(3, item.omraader.size());
            Assert.areEqual('Arbeid', item.omraader[0].themeGroup);
            Assert.areEqual('DAG', item.omraader[0].temaString);
            Assert.areEqual('Pensjon', item.omraader[1].themeGroup);
            Assert.areEqual('PEN', item.omraader[1].temaString);
            Assert.areEqual('Andre områder', item.omraader[2].themeGroup);
            Assert.areEqual('NEW, Test ccode', item.omraader[2].temaString);
        }
    }

    @IsTest
    static void deserializePreservesAllFullmaktAndEndringFields() {
        String body =
            '{"fullmaktId":"00000000-0000-0000-0000-000000000001",' +
            '"fullmaktsgiver":"01234567890","fullmektig":"12345678901",' +
            '"gyldigFraOgMed":"2024-01-01","gyldigTilOgMed":"2027-01-01",' +
            '"leserettigheter":["DAG","PEN"],"skriverettigheter":["PEN"],' +
            '"endringslogg":[{"endringId":4294967296,"registrert":"2023-01-01T10:20:30.000Z",' +
            '"registrertAv":"TEST123","kilde":"ANSATT","hendelse":"ENDRING_AV_BRUKER",' +
            '"gyldigFraOgMed":"2023-01-01","gyldigTilOgMed":null,' +
            '"leserettigheter":["DAG"],"skriverettigheter":[]}]}';

        NKS_FullmaktController.Fullmakt fullmakt = (NKS_FullmaktController.Fullmakt) JSON.deserialize(
            body,
            NKS_FullmaktController.Fullmakt.class
        );

        Assert.areEqual(
            JSON.deserializeUntyped(body),
            JSON.deserializeUntyped(JSON.serialize(fullmakt)),
            'Every documented field must survive parsing, including inherited fields and unused change metadata'
        );
        Assert.areEqual(Date.newInstance(2024, 1, 1), fullmakt.gyldigFraOgMed);
        Assert.areEqual(Date.newInstance(2023, 1, 1), fullmakt.endringslogg[0].gyldigFraOgMed);
        Assert.isNull(fullmakt.endringslogg[0].gyldigTilOgMed);
    }

    public static String historicalFullmakterBody() {
        List<Object> records = new List<Object>();
        for (Integer i = 0; i < 5; i++) {
            records.add(
                new Map<String, Object>{
                    'fullmaktId' => String.valueOf(i),
                    'fullmektig' => 'expired-' + i,
                    'gyldigFraOgMed' => Date.today().addDays(-10),
                    'gyldigTilOgMed' => Date.today().addDays(i - 5),
                    'leserettigheter' => new List<String>{ 'ARP' },
                    'skriverettigheter' => new List<String>(),
                    'endringslogg' => new List<Object>{
                        new Map<String, Object>{
                            'endringId' => 1,
                            'registrert' => Datetime.newInstanceGMT(2023, 12, 31, 0, 0, 0),
                            'hendelse' => 'OPPRETTELSE_AV_BRUKER',
                            'leserettigheter' => new List<String>{ 'ARP' },
                            'skriverettigheter' => new List<String>()
                        },
                        new Map<String, Object>{
                            'endringId' => i + 2,
                            'registrert' => Datetime.newInstanceGMT(2024, 1, 5 - i, 0, 0, 0),
                            'hendelse' => 'OPPHOER_AV_NAV',
                            'leserettigheter' => new List<String>{ 'ARP' },
                            'skriverettigheter' => new List<String>()
                        }
                    }
                }
            );
        }
        return JSON.serialize(records);
    }

    public static String fullmakterBody() {
        List<String> themes = new List<String>{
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
            'YRK',
            'SYK',
            'SYM',
            'UFO'
        };
        List<Object> records = new List<Object>();
        for (Integer i = 0; i < 2; i++) {
            List<Object> changes = new List<Object>{
                new Map<String, Object>{
                    'endringId' => 1,
                    'registrert' => '2024-05-30T10:00:00Z',
                    'hendelse' => 'OPPRETTELSE_AV_BRUKER',
                    'leserettigheter' => themes,
                    'skriverettigheter' => themes
                }
            };
            if (i == 1) {
                changes.add(
                    new Map<String, Object>{
                        'endringId' => 2,
                        'registrert' => '2024-06-01T10:00:00Z',
                        'hendelse' => 'OPPHOER_AV_NAV',
                        'leserettigheter' => themes,
                        'skriverettigheter' => themes
                    }
                );
            }
            records.add(
                new Map<String, Object>{
                    'fullmaktId' => '00000000-0000-0000-0000-00000000000' + i,
                    'fullmaktsgiver' => '01234567890',
                    'fullmektig' => '12345678901',
                    'gyldigFraOgMed' => i == 0 ? Date.today() : Date.newInstance(2024, 5, 31),
                    'gyldigTilOgMed' => i == 0 ? null : Date.newInstance(2024, 6, 1),
                    'leserettigheter' => themes,
                    'skriverettigheter' => themes,
                    'endringslogg' => changes
                }
            );
        }
        return JSON.serialize(records);
    }

}

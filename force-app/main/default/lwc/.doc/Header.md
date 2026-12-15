# Header

Headeren håndteres av [nksPersonHighlightPanel](../nksPersonHighlightPanel/nksPersonHighlightPanel.js) og består av tre deler:

1. [nksPersonHighlightPanelTop](../nksPersonHighlightPanelTop/nksPersonHighlightPanelTop.js): navn, fødselsnummer, kjønnsikon, alder, statsborgerskap, sivilstand, bostatus, målform, Nav-enhet og oppfølgende veileder. Badgene vises ved siden av denne delen.
2. [nksPersonHighlightPanelMid](../nksPersonHighlightPanelMid/nksPersonHighlightPanelMid.js): lenker til Aktivitetsplan og Meldekort.
3. [nksPersonHighlightPanelBot](../nksPersonHighlightPanelBot/nksPersonHighlightPanelBot.js): lenker til fagsystemer. Tilgjengelige lenker avhenger blant annet av persondata, brukerens skills og om brukeren er i fagsone.

Bostatus vises for verdiene `Bosatt`, `Ikke Bosatt` og `Utflyttet`. Målform vises som Bokmål eller Nynorsk. Feltet `INT_KrrWrittenStandard__c` brukes som utgangspunkt, og oppdateres i visningen dersom `NKS_KrrInformationController.getKrrInformation` returnerer språk.

Veilederinformasjon hentes fra `NKS_AktivitetsplanController.getOppfolgingsInfo` og `NKS_NOMController.getEmployeeName`. Veilederen vises ikke ved nasjonal oppfølging.

Hvis fullt navn mangler, vises «Skjermet person». Badger, lenker til Aktivitetsplan/Meldekort og fagsystemlenker skjules da.

## Badgene

[NKS_BadgesController](../../classes/Badges/Controllers/NKS_BadgesController.cls) tilbyr fire separate datakilder:

| Metode                                | Innhold                                                                  | Implementasjon                                                                                                                                                             |
| ------------------------------------- | ------------------------------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `getPersonBadges(personId)`           | Sikkerhetstiltak, dødsfall, vergemål, tolk, syn/hørsel, KRR og skjerming | [NKS_BadgeService.loadPerson](../../classes/Badges/Services/NKS_BadgeService.cls)                                                                                          |
| `getFullmaktBadges(personId)`         | Aktive og historiske fullmakter                                          | [NKS_BadgeService.loadFullmakt](../../classes/Badges/Services/NKS_BadgeService.cls) og [NKS_FullmaktBadgeSource](../../classes/Badges/Sources/NKS_FullmaktBadgeSource.cls) |
| `getArbeidssoekerBadges(personIdent)` | Arbeidssøkerstatus                                                       | [NKS_BadgeService.loadArbeidssoeker](../../classes/Badges/Services/NKS_BadgeService.cls)                                                                                   |
| `getCaseBadges(caseId)`               | Åpne STO-er                                                              | [NKS_StoBadgeService](../../classes/Badges/Services/NKS_StoBadgeService.cls)                                                                                               |

[nksBadgeDtoAdapter](../nksBadgeDtoAdapter/nksBadgeDtoAdapter.js) gjør resultatene om til badger. Headeren setter dem sammen og legger til NOE-badgen. Detaljer for klikkbare badger vises av [nksPersonHighlightPanelBadgeContent](../nksPersonHighlightPanelBadgeContent/nksPersonHighlightPanelBadgeContent.js).

Feil fra datakildene vises i headerens feilpanel. Tilgjengelige badger fra andre kilder kan fortsatt vises.

### Skjerming og egen ansatt

-   `INT_IsNavEmployee__c = true` gir badgen «Skjermet person (Nav Ansatt)».
-   `INT_Confidential__c = FORTROLIG` gir «Skjermet adresse - fortrolig».
-   `INT_Confidential__c = STRENGT_FORTROLIG` eller `STRENGT_FORTROLIG_UTLAND` gir «Skjermet adresse - strengt fortrolig».

Disse vises som røde badger uten detaljvisning.

### NOE

Vises når personen er under oppfølging og `OppfolgingsEnhet.enhetId` fra `getOppfolgingsInfo` er `4154`. Badgen har en egen detaljvisning.

### Sikkerhetstiltak

Viser antall registrerte sikkerhetstiltak som må tas hensyn til ved kontakt med personen.

Data hentes fra relaterte `SecurityMeasure__c`-poster via `SecurityMeasures__r`, ikke fra JSON i et personfelt. Bare poster hvor `INT_ValidToDate__c` er tom eller er i dag eller senere tas med. Spørringen filtrerer ikke på startdato.

Detaljvisningen inneholder tiltakets etikett fra `INT_SecurityMeasure__c`, startdato fra `INT_ValidFromDate__c` og sluttdato fra `INT_ValidToDate__c`.

### Død

Vises når `Person__c.INT_IsDeceased__c = true`. Detaljvisningen bruker dødsdato fra `INT_DateOfDeath__c`.

### Fullmakt

Viser fullmakter der personen er fullmaktsgiver. Fullmaktens områder og handlinger avgjør hva fullmektigen kan gjøre.

Data hentes av `NKS_FullmaktController.getAllFullmakter` via `FullmaktService.getAllFullmakter`, ikke fra `INT_PowerOfAttorney__c`. Resultatet deles i `active` og `history`.

For å vises må fullmakten:

-   ha `gyldigFraOgMed` satt til i dag eller tidligere
-   ikke ha en hendelse av typen `OPPHOER_AV_NAV` eller `OPPHOER_AV_BRUKER`
-   ha minst ett tema i `leserettigheter`

Områdene i visningen hentes fra temakodene i `leserettigheter`. Den nyeste OPPHOER-hendelsen bestemmer historisk status: `OPPHOER_AV_NAV` gir «Utløpt», og `OPPHOER_AV_BRUKER` gir «Avsluttet». Sluttdato overstyrer ikke status.

Temanavn slås opp i `Common_Code__c` med `CRM_Code_Set__c = 'Tema'`, og områdene grupperes ved hjelp av modellene i [NKS_FullmaktController](../../classes/NKS_FullmaktController.cls).

### Vergemål og fremtidsfullmakt

Vises som «Vergemål» når `INT_GuardianshipOrFuturePowerOfAttorney__c` inneholder data. Detaljvisningen viser type, verge/fullmektig, embete, eventuell gyldighetsperiode og tjenesteområder for Nav.

Identitet og tjenesteområder ligger under `vergeEllerFullmektig`. Navn forsøkes først hentet fra tilknyttede kontodata; navnet i JSON brukes hvis oppslaget ikke gir navn.

Eksempel på feltinnhold:

```json
[
    {
        "type": "midlertidigForVoksen",
        "vergeEllerFullmektig": {
            "navn": {
                "fornavn": "Motpart",
                "mellomnavn": null,
                "etternavn": "Motpartsen"
            },
            "motpartsPersonident": "01234567890",
            "tjenesteomraade": [
                {
                    "tjenestevirksomhet": "nav",
                    "tjenesteoppgave": "arbeid"
                }
            ]
        },
        "embete": "Eksempel på embete",
        "folkeregistermetadata": {
            "gyldighetstidspunkt": "2026-01-01T00:00:00Z",
            "opphoerstidspunkt": null
        }
    }
]
```

### Språktolk

Viser behov for språktolk basert på `INT_SpokenLanguageIntepreter__c`. Feltet inneholder semikolonseparerte språkkoder, for eksempel:

```
HR;SV
```

Kodene slås opp i `Common_Code__c` med `CRM_Code_set__c = 'Språk'` og tilsvarende `CRM_Code__c`. Detaljene sorteres på kode og viser språknavn med kode i parentes. Hvis et navn mangler i kodeverket, vises koden alene.

### Syns- og hørselsnedsettelse

Vises når det valgfrie feltet `HOT_DegreeOfHearingAndVisualImpairment__c` finnes, er lesbart for brukeren og inneholder en verdi. Feltets oversatte verdi brukes som etikett. Badgen har ingen detaljvisning.

### KRR reservert

Vises når `INT_KRR_Reservation__c = true`, og forteller at personen er reservert mot digital kommunikasjon i Kontakt- og reservasjonsregisteret. Badgen har ingen detaljvisning.

### Åpne STO-er

Vises bare på Case-recordsider. `NKS_StoBadgeService` finner aktuelle henvendelser for samme konto som saken:

-   Routingen må tilhøre kanalen `Skriv_til_oss`, være klar for routing og ikke være pushet.
-   Brukeren må ha minst én matchende tema-skill og alle spesielle skills som routingen krever for kanal/skjerming. Bare aktive, gyldige skills tas med.
-   Saken må være åpen, ha `STO_Category__c` satt og ikke ha status `In progress`, `On Hold` eller `Reserved`.

Oppslag av routing og skills kjøres i systemmodus, mens oppslag av `Case` og `Thread__c` fortsatt kjøres i brukermodus. Badgen viser derfor bare tråder fra saker som brukeren har tilgang til.

Tilhørende `Thread__c`-poster grupperes på tema (`STO_Category__c`). Antallet tråder brukes i badgeetiketten, og detaljvisningen gir tilgang til trådene.

### Arbeidssøker

Vises når `NKS_arbeidssokerregisteretService.getArbeidssoekerperiode` returnerer minst én periode hvor `avsluttet` er tom. Badgen har ingen detaljvisning.

## Historiske fullmakter

Historiske fullmakter vises som en klikkbar badge sammen med de andre badgene, ikke som en egen mappe.

Data hentes av `NKS_FullmaktBadgeSource.history` via `FullmaktService.getFullmaktsgiverHistorikk`. For hver fullmakt vurderes første element i `fullmaktEndringsloggDetails`. Elementet tas med hvis `opphoert = true` eller `gyldigTilOgMed` er før i dag. Behandlingen stopper etter tre treff i API-responsens rekkefølge.

Detaljene viser fullmektigens navn, periode, status («Avsluttet» eller «Utløpt») og grupperte områder. Visningen håndteres av [historicalPowerOfAttorney.html](../nksPersonHighlightPanelBadgeContent/historicalPowerOfAttorney.html).

Aktive og historiske fullmakter hentes altså gjennom `FullmaktService`; headerkoden gjør ikke et direkte PDL-kall med et historisk-flagg.

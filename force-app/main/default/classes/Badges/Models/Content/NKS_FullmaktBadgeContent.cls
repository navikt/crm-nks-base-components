public class NKS_FullmaktBadgeContent {
    @AuraEnabled
    public String id;
    @AuraEnabled
    public String motpartsRolle;
    @AuraEnabled
    public String motpartsPersonident;
    @AuraEnabled
    public String motpartsNavn;
    @AuraEnabled
    public Date gyldigFraOgMed;
    @AuraEnabled
    public Date gyldigTilOgMed;
    @AuraEnabled
    public List<NKS_FullmaktController.OmraadeGroup> formattedOmraadeListByThemeGroup;
}

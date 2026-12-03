public class NKS_FullmaktHistoryBadgeContent {
    @AuraEnabled
    public String id;
    @AuraEnabled
    public String fullmektigsNavn;
    @AuraEnabled
    public String periode;
    @AuraEnabled
    public String status;
    @AuraEnabled
    public List<NKS_FullmaktController.OmraadeGroup> formattedOmraadeListByThemeGroup;
}

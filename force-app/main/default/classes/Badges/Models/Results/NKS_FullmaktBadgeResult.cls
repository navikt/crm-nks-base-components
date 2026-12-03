public class NKS_FullmaktBadgeResult extends NKS_BadgeSourceResult {
    @AuraEnabled
    public List<NKS_FullmaktBadgeContent> current = new List<NKS_FullmaktBadgeContent>();
    @AuraEnabled
    public List<NKS_FullmaktHistoryBadgeContent> history = new List<NKS_FullmaktHistoryBadgeContent>();
}

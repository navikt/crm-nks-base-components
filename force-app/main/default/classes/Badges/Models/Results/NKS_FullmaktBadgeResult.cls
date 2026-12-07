public class NKS_FullmaktBadgeResult extends NKS_BadgeSourceResult {
    @AuraEnabled
    public List<NKS_FullmaktController.FullmaktVisning> active = new List<NKS_FullmaktController.FullmaktVisning>();
    @AuraEnabled
    public List<NKS_FullmaktController.FullmaktVisning> history = new List<NKS_FullmaktController.FullmaktVisning>();
}

public class NKS_PersonBadgeResult extends NKS_BadgeSourceResult {
    @AuraEnabled
    public Boolean isNavEmployee = false;
    @AuraEnabled
    public String confidentialityLabel;
    @AuraEnabled
    public List<NKS_SecurityMeasureBadgeContent> securityMeasures = new List<NKS_SecurityMeasureBadgeContent>();
    @AuraEnabled
    public NKS_DeathBadgeContent death;
    @AuraEnabled
    public String deathLabel = Person__c.INT_IsDeceased__c.getDescribe().getLabel();
    @AuraEnabled
    public Boolean hasGuardianship = false;
    @AuraEnabled
    public List<NKS_GuardianshipBadgeContent> guardianships = new List<NKS_GuardianshipBadgeContent>();
    @AuraEnabled
    public List<NKS_LanguageBadgeContent> languages = new List<NKS_LanguageBadgeContent>();
    @AuraEnabled
    public String languageLabel = Person__c.INT_SpokenLanguageIntepreter__c.getDescribe().getLabel();
    @AuraEnabled
    public String impairmentLabel;
    @AuraEnabled
    public String krrLabel;
}

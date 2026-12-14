public class NKS_LanguageBadgeContent {
    @AuraEnabled
    public String id;
    @AuraEnabled
    public String language;

    public NKS_LanguageBadgeContent(String code, String language) {
        this.id = code;
        this.language = language;
    }
}

public class NKS_DeathBadgeContent {
    @AuraEnabled
    public String id = 'death';
    @AuraEnabled
    public Date dateOfDeath;

    public NKS_DeathBadgeContent(Date dateOfDeath) {
        this.dateOfDeath = dateOfDeath;
    }
}

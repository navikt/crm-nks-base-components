public class NKS_GuardianshipBadgeContent {
    @AuraEnabled
    public String id;
    @AuraEnabled
    public String typeLabel;
    @AuraEnabled
    public String motpartLabel;
    @AuraEnabled
    public String embete;
    @AuraEnabled
    public Validity folkeregistermetadata = new Validity();
    @AuraEnabled
    public Guardian vergeEllerFullmektig = new Guardian();

    public class Validity {
        @AuraEnabled
        public Datetime gyldighetstidspunkt;
        @AuraEnabled
        public Datetime opphoerstidspunkt;
    }

    public class Guardian {
        @AuraEnabled
        public String tjenesteomraadeLabel;
    }
}

public class NKS_SecurityMeasureBadgeContent {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String SecurityMeasure;
    @AuraEnabled
    public Date FromDate;
    @AuraEnabled
    public Date ToDate;

    public NKS_SecurityMeasureBadgeContent(SecurityMeasure__c measure) {
        id = measure.Id;
        SecurityMeasure = measure.INT_SecurityMeasure__c;
        FromDate = measure.INT_ValidFromDate__c;
        ToDate = measure.INT_ValidToDate__c;
    }
}

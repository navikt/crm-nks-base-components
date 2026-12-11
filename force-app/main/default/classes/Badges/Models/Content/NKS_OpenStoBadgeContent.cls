public class NKS_OpenStoBadgeContent {
    @AuraEnabled
    public String id = 'openSTO';
    @AuraEnabled
    public String queue;
    @AuraEnabled
    public Integer threadSize;
    @AuraEnabled
    public List<Thread__c> threadList;

    public NKS_OpenStoBadgeContent(String queue, List<Thread__c> threads) {
        this.queue = queue;
        threadSize = threads.size();
        threadList = threads;
    }
}

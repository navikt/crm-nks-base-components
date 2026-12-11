public with sharing class NKS_PersonNameUtility {
    public static Map<String, String> getNames(Set<String> idents) {
        idents.remove(null);
        idents.remove('');
        Map<String, String> names = new Map<String, String>();
        if (!idents.isEmpty()) {
            for (Account account : [
                SELECT Name, CRM_Person__r.Name, CRM_Person__r.NKS_Full_Name__c
                FROM Account
                WHERE CRM_Person__c != NULL AND CRM_Person__r.Name IN :idents
                WITH USER_MODE
            ]) {
                names.put(
                    account.CRM_Person__r.Name,
                    String.isNotBlank(account.CRM_Person__r.NKS_Full_Name__c)
                        ? account.CRM_Person__r.NKS_Full_Name__c
                        : account.Name
                );
            }
        }
        return names;
    }
}

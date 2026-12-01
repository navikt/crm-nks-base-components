public with sharing class nksGetSecurityWarning {

    @AuraEnabled(cacheable=true)
    public static String getSecurityWarning(Id recordId, String relationshipField, String objectApiName) {
        List<Security_Warning__Mdt> secWarnings = [Select Id, Account__c, Warning_text__c from Security_Warning__Mdt];
        if(secWarnings.isEmpty())
            return null;
        
        Id personId = null;
        String queryString = 'SELECT ' + relationshipField + ' FROM ' + objectApiName + ' WHERE Id = :recordId LIMIT 1';
        List<SObject> objList = Database.query(String.escapeSingleQuotes(queryString));
        if (!objList.isEmpty()) {
            personId = (Id) getFieldValue(objList[0], relationshipField);
        }
        for(Security_Warning__Mdt secWarning : secWarnings) {
            if(secWarning.Account__c == personId) {
                return secWarning.Warning_text__c;
            }
        }
        return null;
    }

    /**
     * @description recursive method for collecting the value of a field on a sObject
     */
    private static Object getFieldValue(SObject obj, String fieldName) {
        List<String> fieldNameList = fieldName.split('\\.');

        if (fieldNameList.size() > 1) {
            SObject nestedObj = obj.getSObject(fieldNameList.remove(0));
            if (nestedObj == null) {
                return null;
            }
            return getFieldValue(nestedObj, String.join(fieldNameList, '.'));
        }

        return obj.get(fieldNameList[0]);
    }

}
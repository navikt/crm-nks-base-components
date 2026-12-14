public virtual class NKS_BadgeSourceResult {
    @AuraEnabled
    public List<String> errors = new List<String>();

    public void reportError(String operation, Exception error) {
        LoggerUtility logger = new LoggerUtility('PersonBadges');
        logger.exception(error, CRM_ApplicationDomain.Domain.NKS);
        logger.publish();
        errors.add(operation + ': ' + error.getMessage());
    }
}

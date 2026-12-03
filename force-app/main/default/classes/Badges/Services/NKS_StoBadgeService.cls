public with sharing class NKS_StoBadgeService {
    @TestVisible
    private static RoutingSelector selector = new RoutingSelector();

    public static void load(Id caseId, NKS_CaseBadgeResult result) {
        NKS_BadgeService.requireType(caseId, Case.SObjectType);
        List<Case> cases = [SELECT AccountId FROM Case WHERE Id = :caseId WITH USER_MODE];
        if (cases.isEmpty()) {
            throw new NKS_BadgeService.BadgeSourceException('Saken finnes ikke eller er ikke tilgjengelig');
        }
        List<Id> eligibleCaseIds = findEligiblePendingCaseIds(cases[0].AccountId);
        if (eligibleCaseIds.isEmpty()) {
            return;
        }
        List<Thread__c> threads = [
            SELECT Id, STO_Category__c, CRM_Thread_Type__c, CRM_Latest_Message_Datetime__c
            FROM Thread__c
            WHERE
                CRM_Case__c IN (
                    SELECT Id
                    FROM Case
                    WHERE
                        Id IN :eligibleCaseIds
                        AND IsClosed = FALSE
                        AND STO_Category__c != NULL
                        AND Status NOT IN ('In progress', 'On Hold', 'Reserved')
                )
            WITH USER_MODE
            ORDER BY STO_Category__c, CRM_Latest_Message_Datetime__c DESC, Id
        ];
        appendCategoryGroups(threads, result);
    }

    private static List<Id> findEligiblePendingCaseIds(Id accountId) {
        Set<String> confidentialitySkillNames = new Set<String>{ 'Fortrolig_addresse', 'Skjermede_personer' };
        Set<String> originSkillNames = new Set<String>{ 'BTO', 'STO' };
        Set<String> themeSkillNames = new Set<String>();
        for (Schema.PicklistEntry entry : Case.STO_Category__c.getDescribe().getPicklistValues()) {
            themeSkillNames.add(entry.getLabel() == 'Ufør' ? 'Ufoeretrygd' : entry.getLabel());
        }
        Set<String> allSkillNames = new Set<String>(themeSkillNames);
        allSkillNames.addAll(confidentialitySkillNames);
        allSkillNames.addAll(originSkillNames);
        Set<Id> userThemeSkillIds = new Set<Id>();
        Set<Id> userSpecialSkillIds = new Set<Id>();
        for (ServiceResourceSkill resourceSkill : selector.findCurrentUserSkills(allSkillNames)) {
            if (
                confidentialitySkillNames.contains(resourceSkill.Skill.DeveloperName) ||
                originSkillNames.contains(resourceSkill.Skill.DeveloperName)
            ) {
                userSpecialSkillIds.add(resourceSkill.SkillId);
            } else {
                userThemeSkillIds.add(resourceSkill.SkillId);
            }
        }
        if (userThemeSkillIds.isEmpty()) {
            return new List<Id>();
        }
        Set<String> specialSkillNames = new Set<String>(confidentialitySkillNames);
        specialSkillNames.addAll(originSkillNames);
        Set<Id> specialSkillIds = new Set<Id>();
        for (Skill skill : selector.findSpecialSkills(specialSkillNames)) {
            specialSkillIds.add(skill.Id);
        }
        Set<Id> themeMatchedRoutingIds = new Set<Id>();
        Set<Id> routingIdsMissingSpecialSkills = new Set<Id>();
        Set<Id> relevantSkillIds = new Set<Id>(userThemeSkillIds);
        relevantSkillIds.addAll(specialSkillIds);
        for (SkillRequirement requirement : selector.findSkillRequirements(relevantSkillIds)) {
            if (userThemeSkillIds.contains(requirement.SkillId)) {
                themeMatchedRoutingIds.add(requirement.RelatedRecordId);
            }
            if (specialSkillIds.contains(requirement.SkillId) && !userSpecialSkillIds.contains(requirement.SkillId)) {
                routingIdsMissingSpecialSkills.add(requirement.RelatedRecordId);
            }
        }
        List<Id> eligibleCaseIds = new List<Id>();
        for (
            PendingServiceRouting routing : selector.findEligiblePendingRoutings(
                accountId,
                themeMatchedRoutingIds,
                routingIdsMissingSpecialSkills
            )
        ) {
            eligibleCaseIds.add(routing.WorkItemId);
        }
        return eligibleCaseIds;
    }

    @TestVisible
    private static void appendCategoryGroups(List<Thread__c> threads, NKS_CaseBadgeResult result) {
        if (threads.isEmpty()) {
            return;
        }
        Map<String, List<Thread__c>> threadsByCategory = new Map<String, List<Thread__c>>();
        for (Thread__c thread : threads) {
            if (!threadsByCategory.containsKey(thread.STO_Category__c)) {
                threadsByCategory.put(thread.STO_Category__c, new List<Thread__c>());
            }
            threadsByCategory.get(thread.STO_Category__c).add(thread);
        }
        List<String> categories = new List<String>(threadsByCategory.keySet());
        categories.sort();
        for (String category : categories) {
            result.openStoQueues.add(new NKS_OpenStoBadgeContent(category, threadsByCategory.get(category)));
        }
    }

    // We use a virtual class for route selector so that we can override it in tests
    public virtual class RoutingSelector {
        public virtual List<ServiceResourceSkill> findCurrentUserSkills(Set<String> skillDeveloperNames) {
            return [
                SELECT SkillId, Skill.DeveloperName
                FROM ServiceResourceSkill
                WHERE
                    ServiceResource.RelatedRecordId = :UserInfo.getUserId()
                    AND Skill.DeveloperName IN :skillDeveloperNames
                    AND EffectiveStartDate <= TODAY
                    AND (EffectiveEndDate = NULL
                    OR EffectiveEndDate >= TODAY)
                    AND ServiceResource.IsActive = TRUE
                WITH USER_MODE
            ];
        }

        public virtual List<Skill> findSpecialSkills(Set<String> skillDeveloperNames) {
            return [SELECT Id FROM Skill WHERE DeveloperName IN :skillDeveloperNames WITH USER_MODE];
        }

        public virtual List<SkillRequirement> findSkillRequirements(Set<Id> skillIds) {
            return [SELECT RelatedRecordId, SkillId FROM SkillRequirement WHERE SkillId IN :skillIds WITH USER_MODE];
        }

        public virtual List<PendingServiceRouting> findEligiblePendingRoutings(
            Id accountId,
            Set<Id> themeMatchedRoutingIds,
            Set<Id> routingIdsMissingSpecialSkills
        ) {
            return [
                SELECT WorkItemId
                FROM PendingServiceRouting
                WHERE
                    WorkItem.AccountId = :accountId
                    AND Id IN :themeMatchedRoutingIds
                    AND Id NOT IN :routingIdsMissingSpecialSkills
                    AND ServiceChannel.DeveloperName = 'Skriv_til_oss'
                    AND IsReadyForRouting = TRUE
                    AND IsPushed = FALSE
                WITH USER_MODE
            ];
        }
    }
}

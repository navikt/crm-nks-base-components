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
        List<PendingServiceRouting> pendingRoutings = selector.findPendingRoutings(accountId);
        if (pendingRoutings.isEmpty()) {
            return new List<Id>();
        }
        Set<Id> pendingRoutingIds = new Map<Id, PendingServiceRouting>(pendingRoutings).keySet();
        Set<String> confidentialitySkillNames = new Set<String>{ 'Fortrolig_addresse', 'Skjermede_personer' };
        Set<String> originSkillNames = new Set<String>{ 'BTO', 'STO' };
        Set<String> specialSkillNames = new Set<String>(confidentialitySkillNames);
        specialSkillNames.addAll(originSkillNames);
        Set<String> themeSkillNames = new Set<String>();
        for (Schema.PicklistEntry entry : Case.STO_Category__c.getDescribe().getPicklistValues()) {
            themeSkillNames.add(entry.getLabel() == 'Ufør' ? 'Ufoeretrygd' : entry.getLabel());
        }
        Set<String> allSkillNames = new Set<String>(themeSkillNames);
        allSkillNames.addAll(specialSkillNames);
        Set<Id> userThemeSkillIds = new Set<Id>();
        Set<Id> userSpecialSkillIds = new Set<Id>();
        for (ServiceResourceSkill resourceSkill : selector.findCurrentUserSkills(allSkillNames)) {
            if (specialSkillNames.contains(resourceSkill.Skill.DeveloperName)) {
                userSpecialSkillIds.add(resourceSkill.SkillId);
            } else {
                userThemeSkillIds.add(resourceSkill.SkillId);
            }
        }
        if (userThemeSkillIds.isEmpty()) {
            return new List<Id>();
        }
        Set<Id> themeMatchedRoutingIds = new Set<Id>();
        Set<Id> routingIdsMissingSpecialSkills = new Set<Id>();
        for (SkillRequirement requirement : selector.findSkillRequirements(pendingRoutingIds)) {
            if (userThemeSkillIds.contains(requirement.SkillId)) {
                themeMatchedRoutingIds.add(requirement.RelatedRecordId);
            }
            if (
                specialSkillNames.contains(requirement.Skill.DeveloperName) &&
                !userSpecialSkillIds.contains(requirement.SkillId)
            ) {
                routingIdsMissingSpecialSkills.add(requirement.RelatedRecordId);
            }
        }
        List<Id> eligibleCaseIds = new List<Id>();
        for (PendingServiceRouting routing : pendingRoutings) {
            if (themeMatchedRoutingIds.contains(routing.Id) && !routingIdsMissingSpecialSkills.contains(routing.Id)) {
                eligibleCaseIds.add(routing.WorkItemId);
            }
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
                WITH SYSTEM_MODE
            ];
        }

        public virtual List<SkillRequirement> findSkillRequirements(Set<Id> pendingRoutingIds) {
            return [
                SELECT RelatedRecordId, SkillId, Skill.DeveloperName
                FROM SkillRequirement
                WHERE RelatedRecordId IN :pendingRoutingIds
                WITH SYSTEM_MODE
            ];
        }

        public virtual List<PendingServiceRouting> findPendingRoutings(Id accountId) {
            return [
                SELECT Id, WorkItemId
                FROM PendingServiceRouting
                WHERE
                    WorkItem.AccountId = :accountId
                    AND ServiceChannel.DeveloperName = 'Skriv_til_oss'
                    AND IsReadyForRouting = TRUE
                    AND IsPushed = FALSE
                WITH SYSTEM_MODE
            ];
        }
    }
}

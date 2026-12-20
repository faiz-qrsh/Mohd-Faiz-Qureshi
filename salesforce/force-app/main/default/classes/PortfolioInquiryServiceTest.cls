@IsTest
private class PortfolioInquiryServiceTest {

    private static String payload(Map<String, Object> overrides) {
        Map<String, Object> body = new Map<String, Object>{
            'name' => 'Jane Doe',
            'email' => 'jane@example.com',
            'company' => 'Acme',
            'service' => 'Integration',
            'budget' => '$5k - $15k',
            'subject' => 'Need a DocuSign integration',
            'message' => 'Hi Faiz, can you help us?',
            'page' => 'https://faiz-qrsh.github.io/'
        };
        body.putAll(overrides);
        return JSON.serialize(body);
    }

    private static void callEndpoint(String body) {
        RestRequest req = new RestRequest();
        req.requestURI = '/services/apexrest/portfolio/inquiry';
        req.httpMethod = 'POST';
        req.requestBody = body == null ? null : Blob.valueOf(body);
        RestContext.request = req;
        RestContext.response = new RestResponse();
        PortfolioInquiryService.submit();
    }

    private static Map<String, Object> responseBody() {
        return (Map<String, Object>) JSON.deserializeUntyped(RestContext.response.responseBody.toString());
    }

    @IsTest
    static void createsInquiry() {
        Test.startTest();
        callEndpoint(payload(new Map<String, Object>()));
        Test.stopTest();

        Assert.areEqual(201, RestContext.response.statusCode, 'Valid request should be created');
        Map<String, Object> res = responseBody();
        Assert.isTrue((Boolean) res.get('success'), 'Response should report success');
        Assert.isTrue(((String) res.get('reference')).startsWith('INQ-'), 'Reference should be the inquiry number');

        Portfolio_Inquiry__c inquiry = [
            SELECT Full_Name__c, Email__c, Service__c, Budget__c, Status__c
            FROM Portfolio_Inquiry__c
        ];
        Assert.areEqual('Jane Doe', inquiry.Full_Name__c);
        Assert.areEqual('jane@example.com', inquiry.Email__c);
        Assert.areEqual('Integration', inquiry.Service__c);
        Assert.areEqual('$5k - $15k', inquiry.Budget__c);
        Assert.areEqual('New', inquiry.Status__c);
    }

    @IsTest
    static void unknownPicklistValuesAreDropped() {
        callEndpoint(payload(new Map<String, Object>{ 'service' => 'Hack', 'budget' => '1 million' }));

        Portfolio_Inquiry__c inquiry = [SELECT Service__c, Budget__c FROM Portfolio_Inquiry__c];
        Assert.isNull(inquiry.Service__c, 'Invalid service should not be stored');
        Assert.isNull(inquiry.Budget__c, 'Invalid budget should not be stored');
    }

    @IsTest
    static void honeypotIsSilentlyIgnored() {
        callEndpoint(payload(new Map<String, Object>{ 'website' => 'http://spam.example' }));

        Assert.areEqual(200, RestContext.response.statusCode);
        Assert.areEqual(0, [SELECT COUNT() FROM Portfolio_Inquiry__c], 'Bot submissions must not be stored');
    }

    @IsTest
    static void rejectsMissingFields() {
        callEndpoint(payload(new Map<String, Object>{ 'name' => '  ' }));
        Assert.areEqual(400, RestContext.response.statusCode, 'Missing name should be rejected');

        callEndpoint(payload(new Map<String, Object>{ 'message' => null }));
        Assert.areEqual(400, RestContext.response.statusCode, 'Missing message should be rejected');

        Assert.areEqual(0, [SELECT COUNT() FROM Portfolio_Inquiry__c]);
    }

    @IsTest
    static void rejectsInvalidEmail() {
        callEndpoint(payload(new Map<String, Object>{ 'email' => 'not-an-email' }));
        Assert.areEqual(400, RestContext.response.statusCode);
        Assert.isFalse((Boolean) responseBody().get('success'));
    }

    @IsTest
    static void rejectsBadPayloads() {
        callEndpoint(null);
        Assert.areEqual(400, RestContext.response.statusCode, 'Empty body should be rejected');

        callEndpoint('{not json');
        Assert.areEqual(400, RestContext.response.statusCode, 'Malformed JSON should be rejected');
    }

    @IsTest
    static void throttlesRepeatedSubmissions() {
        for (Integer i = 0; i < PortfolioInquiryService.MAX_PER_HOUR; i++) {
            callEndpoint(payload(new Map<String, Object>()));
        }
        callEndpoint(payload(new Map<String, Object>()));

        Assert.areEqual(429, RestContext.response.statusCode, 'Too many submissions should be throttled');
        Assert.areEqual(PortfolioInquiryService.MAX_PER_HOUR, [SELECT COUNT() FROM Portfolio_Inquiry__c]);
    }

    @IsTest
    static void bugFixIsHighPriorityAndDueToday() {
        Test.startTest();
        callEndpoint(payload(new Map<String, Object>{ 'service' => 'Bug Fix (24 hours)', 'budget' => null }));
        Test.stopTest();

        Portfolio_Inquiry__c inquiry = [SELECT Service__c, Priority__c, Follow_Up_Date__c FROM Portfolio_Inquiry__c];
        Assert.areEqual('Bug Fix (24 hours)', inquiry.Service__c);
        Assert.areEqual('High', inquiry.Priority__c, 'Bug fixes should be high priority');
        Assert.areEqual(Date.today(), inquiry.Follow_Up_Date__c, 'Bug fixes should be followed up the same day');
    }

    @IsTest
    static void flowSetsFollowUpAndCreatesTask() {
        Test.startTest();
        callEndpoint(payload(new Map<String, Object>()));
        Test.stopTest();

        Portfolio_Inquiry__c inquiry = [SELECT Id, Priority__c, Follow_Up_Date__c FROM Portfolio_Inquiry__c];
        Assert.areEqual('High', inquiry.Priority__c, 'A $5k - $15k budget should be high priority');
        Assert.isNotNull(inquiry.Follow_Up_Date__c, 'Follow-up date should be set');
        Assert.isTrue(inquiry.Follow_Up_Date__c > Date.today(), 'Follow-up should be in the future');
        Assert.areEqual(1, [SELECT COUNT() FROM Task WHERE WhatId = :inquiry.Id], 'A follow-up task should be created');
    }
}

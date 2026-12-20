/**
 * Public endpoint for the portfolio website's contact form.
 *
 * Exposed through the "Portfolio API" Salesforce Site, so it is called by the
 * site guest user:
 *   POST https://<site-domain>/portfolioapi/services/apexrest/portfolio/inquiry
 *   Body (JSON, sent as text/plain to avoid a CORS preflight):
 *   { "name", "email", "company", "service", "budget", "subject", "message", "page", "website" }
 *
 * "website" is a honeypot field: real visitors never see it, bots fill it in.
 * Records are owned by the site's default guest-record owner.
 */
@RestResource(urlMapping='/portfolio/inquiry')
global without sharing class PortfolioInquiryService {

    @TestVisible
    private static final Integer MAX_PER_HOUR = 3;
    private static final Integer MAX_BODY_LENGTH = 40000;
    private static final Pattern EMAIL_PATTERN = Pattern.compile(
        '^[A-Za-z0-9._%+\\-]+@[A-Za-z0-9.\\-]+\\.[A-Za-z]{2,}$'
    );

    public class InquiryRequest {
        public String name;
        public String email;
        public String company;
        public String service;
        public String budget;
        public String subject;
        public String message;
        public String page;
        public String website; // honeypot
    }

    global class Result {
        public Boolean success;
        public String message;
        public String reference;
        @TestVisible transient Integer statusCode;

        Result(Integer statusCode, Boolean success, String message, String reference) {
            this.statusCode = statusCode;
            this.success = success;
            this.message = message;
            this.reference = reference;
        }
    }

    @HttpPost
    global static void submit() {
        RestResponse res = RestContext.response;
        res.addHeader('Content-Type', 'application/json');
        // The website posts as text/plain (a CORS "simple request", so no preflight).
        // This header lets the browser read the reply. No cookies or credentials are involved.
        res.addHeader('Access-Control-Allow-Origin', '*');
        Result result;
        try {
            Blob body = RestContext.request.requestBody;
            result = handle(body == null ? null : body.toString());
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Portfolio inquiry failed: ' + e.getMessage());
            result = new Result(500, false, 'Something went wrong. Please email me directly.', null);
        }
        res.statusCode = result.statusCode;
        res.responseBody = Blob.valueOf(JSON.serialize(result, true));
    }

    @TestVisible
    private static Result handle(String body) {
        if (String.isBlank(body) || body.length() > MAX_BODY_LENGTH) {
            return new Result(400, false, 'The request was empty or too large.', null);
        }

        InquiryRequest req;
        try {
            req = (InquiryRequest) JSON.deserialize(body, InquiryRequest.class);
        } catch (JSONException e) {
            return new Result(400, false, 'The request was not valid JSON.', null);
        }

        // Bots fill the hidden field. Pretend it worked so they don't retry.
        if (String.isNotBlank(req.website)) {
            return new Result(200, true, 'Thanks! Your message has been received.', null);
        }

        String name = clip(req.name, 120);
        String email = clip(req.email, 80);
        String message = clip(req.message, 32000);
        if (String.isBlank(name) || String.isBlank(message)) {
            return new Result(400, false, 'Please add your name and a message.', null);
        }
        if (String.isBlank(email) || !EMAIL_PATTERN.matcher(email).matches()) {
            return new Result(400, false, 'Please enter a valid email address.', null);
        }

        Datetime oneHourAgo = System.now().addHours(-1);
        Integer recent = [
            SELECT COUNT()
            FROM Portfolio_Inquiry__c
            WHERE Email__c = :email AND CreatedDate >= :oneHourAgo
        ];
        if (recent >= MAX_PER_HOUR) {
            return new Result(429, false, 'You have sent several messages already. I will get back to you soon.', null);
        }

        Portfolio_Inquiry__c inquiry = new Portfolio_Inquiry__c(
            Full_Name__c = name,
            Email__c = email,
            Company__c = clip(req.company, 120),
            Subject__c = clip(req.subject, 255),
            Message__c = message,
            Service__c = validPicklistValue(Portfolio_Inquiry__c.Service__c, req.service),
            Budget__c = validPicklistValue(Portfolio_Inquiry__c.Budget__c, req.budget),
            Source_Page__c = clip(req.page, 255),
            Status__c = 'New'
        );
        insert inquiry;

        String reference = [SELECT Name FROM Portfolio_Inquiry__c WHERE Id = :inquiry.Id].Name;
        return new Result(201, true, 'Thanks! Your message has been received.', reference);
    }

    private static String clip(String value, Integer maxLength) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.length() > maxLength ? trimmed.substring(0, maxLength) : trimmed;
    }

    /** Returns the value if it is an active picklist value, otherwise null. */
    private static String validPicklistValue(Schema.SObjectField field, String value) {
        if (String.isBlank(value)) {
            return null;
        }
        for (Schema.PicklistEntry entry : field.getDescribe().getPicklistValues()) {
            if (entry.isActive() && entry.getValue() == value.trim()) {
                return entry.getValue();
            }
        }
        return null;
    }
}

# Portfolio inquiries in Salesforce

The website's contact form saves each enquiry in Salesforce (org alias `faiz-dev`).

## How it works

1. **Website:** `assets/js/main.js` posts the form as JSON to a public Apex REST endpoint:
   `https://faiz-techila-dev-ed.develop.my.salesforce-sites.com/liveAgentSetupFlow/services/apexrest/portfolio/inquiry`.
   If Salesforce can't be reached, the form falls back to Formcarry (email).
2. **`PortfolioInquiryService`:** this Apex class validates the input (required fields, email format,
   allowed picklist values, a honeypot field against spam bots, and at most 3 messages per email per hour), then creates a
   `Portfolio_Inquiry__c` record. The site's default guest-record owner becomes the record owner.
3. **`Portfolio_Inquiry_Automation`:** this record-triggered Flow:
   - sets **Priority** to High for budgets of $5k+ or Implementation requests, and Normal otherwise
   - sets **Follow-Up Date** to the next business day
   - creates a follow-up **Task** for the owner
   - **emails** the owner the enquiry details

   The Task and email steps have fault paths, so a failure there never loses the enquiry.

## Components

| Type | Name |
| --- | --- |
| Custom object | `Portfolio_Inquiry__c` (11 fields, 2 list views, tab) |
| Apex | `PortfolioInquiryService`, `PortfolioInquiryServiceTest` (8 tests) |
| Flow | `Portfolio_Inquiry_Automation` |
| Permission set | `Portfolio_Inquiry_Manager` |

The endpoint is served by the org's existing **Chat Setup Flow Site**. A Developer Edition org allows only
one site. The only change made to that site was granting its guest profile access to the
`PortfolioInquiryService` Apex class.

## Deploy

```bash
sf project deploy start -o faiz-dev -d force-app --test-level RunSpecifiedTests --tests PortfolioInquiryServiceTest
```

// Helper a candidate (or interviewer) can run during the demo to drive the
// async leg of the Provider Onboarding flow. Edit the jobId and pass/reason
// below, then run:
//
//   sf apex run --file scripts/apex/simulate-psv-callback.apex
//
// This hands a PsvCallbackPayload back to whatever mechanism the candidate
// built to receive async results. Because the mock service itself does not
// persist anything, YOU (or the candidate's code) must do something with
// the returned payload — publish a platform event, enqueue a queueable,
// invoke an @InvocableMethod, update the Provider__c record directly, etc.

String jobId = 'PSV-REPLACE_ME'; // paste the jobId returned by MockPsvService.submit()
Boolean pass = true;
String reason = null;             // if pass=false, set to e.g. 'Sanctions list hit'

PsvCallbackPayload payload = new MockPsvService().simulateCallback(jobId, pass, reason);

System.debug('Simulated PSV callback: ' + JSON.serialize(payload));
System.debug('Now run the handler you built — the rubric cares which pattern you chose.');

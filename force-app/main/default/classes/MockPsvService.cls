/**
 * Simulated Primary Source Verification service. In a real credentialing
 * pipeline this would be a long-running external workflow (minutes to hours)
 * that eventually calls Salesforce back with a PASS/FAIL result. The mock
 * decouples the two halves of that flow so the architect's design choices
 * (inbound REST callback vs scheduled poller vs pub/sub from a listener)
 * can all be exercised against the same contract.
 *
 * Candidate contract (do NOT change):
 *   submit(Id providerId) returns PsvSubmitResult
 *   simulateCallback(String jobId, Boolean pass, String reason) returns void
 *
 * simulateCallback is the seam. Whatever the candidate builds to receive
 * the async result — an @InvocableMethod, a REST resource, a Platform
 * Event subscriber, a scheduled job — they can drive it from anonymous
 * Apex by invoking simulateCallback directly, and the rubric stays
 * consistent across implementations.
 *
 * Job ID format: PSV-<18 chars of alphanumerics>. Fits in
 * Provider__c.Verification_Job_Id__c (Text 64).
 */
public with sharing class MockPsvService {
    public class PsvServiceException extends Exception {
    }

    public PsvSubmitResult submit(Id providerId) {
        if (providerId == null) {
            throw new PsvServiceException('providerId is required');
        }

        PsvSubmitResult result = new PsvSubmitResult();
        result.jobId = 'PSV-' + generateToken(18);
        result.submittedAt = Datetime.now();
        return result;
    }

    /**
     * Drives the async side of the flow. Candidates wire their own handler
     * (however they chose to model the return path) against PsvCallbackPayload;
     * this method builds that payload and hands it to them so the rubric
     * doesn't care which pattern they picked.
     *
     * Deliberately does NOT persist anything — updating Provider__c is the
     * candidate's job, and making the service do it would remove signal.
     */
    public PsvCallbackPayload simulateCallback(
        String jobId,
        Boolean pass,
        String reason
    ) {
        if (String.isBlank(jobId)) {
            throw new PsvServiceException('jobId is required');
        }

        PsvCallbackPayload payload = new PsvCallbackPayload();
        payload.jobId = jobId;
        payload.status = pass ? 'PASS' : 'FAIL';
        payload.reason = reason;
        payload.completedAt = Datetime.now();
        return payload;
    }

    private static String generateToken(Integer length) {
        final String alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
        String token = '';
        while (token.length() < length) {
            Integer idx = Math.mod(Math.abs(Crypto.getRandomInteger()), alphabet.length());
            token += alphabet.substring(idx, idx + 1);
        }
        return token;
    }
}

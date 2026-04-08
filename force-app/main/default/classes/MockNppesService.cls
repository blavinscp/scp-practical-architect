/**
 * Simulated NPPES (National Plan & Provider Enumeration System) lookup. In a
 * production integration this would be an HTTP callout to npiregistry.cms.hhs.gov
 * wrapped in a mockable service class — for the exam, everything stays in-org
 * so the candidate doesn't need to wire Named Credentials or Remote Site
 * Settings.
 *
 * Candidate contract (do NOT change without also updating the rubric):
 *   lookup(String npi) returns NppesResponse
 *
 * Behavioral matrix — documented in ARCHITECT_INTERVIEWER_NOTES.md ONLY:
 *   npi ending in 0000 -> response.isValid = false, errorCode = 'NOT_FOUND'
 *   npi ending in 9999 -> throws CalloutException (transient failure)
 *   anything else      -> PASS with canned data
 *
 * Edge cases surfaced but not announced: null/blank NPI raises
 * IllegalArgumentException so candidates can decide how to guard their
 * integration procedure.
 */
public with sharing class MockNppesService {
    public class IllegalArgumentException extends Exception {
    }

    public NppesResponse lookup(String npi) {
        if (String.isBlank(npi)) {
            throw new IllegalArgumentException('NPI is required');
        }

        NppesResponse response = new NppesResponse();
        response.enumeration = npi;

        if (npi.endsWith('9999')) {
            // Simulate a transient upstream failure so candidates can reason
            // about retry, circuit breakers, and how errors surface in
            // OmniStudio integration procedures.
            throw new CalloutException(
                'Simulated NPPES transient failure for NPI ' + npi
            );
        }

        if (npi.endsWith('0000')) {
            response.isValid = false;
            response.errorCode = 'NOT_FOUND';
            return response;
        }

        // Canned PASS shape — fields chosen to mirror the real NPPES payload
        // a credentialing workflow would consume.
        response.isValid = true;
        response.fullName = 'Dr. Ada Lovelace';
        response.primarySpecialty = 'Hospitalist';
        response.errorCode = null;
        return response;
    }
}

// Smoke-test the mock external services the architect exam ships. Runs as
// part of scripts/setup.sh — any System.assert failure here aborts the
// setup with a non-zero exit so interviewers know the org is broken before
// handing it to a candidate.
//
// This script is NOT candidate-facing. It's safe to document the hidden
// test-data patterns here because candidates won't run it.

System.debug('=== architect-exam smoke test BEGIN ===');

MockNppesService nppes = new MockNppesService();
MockPsvService psv = new MockPsvService();

// --- NPPES: PASS path ---
NppesResponse pass = nppes.lookup('1234567890');
System.assertEquals(true, pass.isValid, 'PASS NPI should be valid');
System.assertNotEquals(null, pass.fullName, 'PASS NPI should have a name');
System.assertEquals(null, pass.errorCode, 'PASS NPI should have no error code');

// --- NPPES: NOT_FOUND path (NPI ending in 0000) ---
NppesResponse notFound = nppes.lookup('1230000000');
System.assertEquals(false, notFound.isValid, 'NPI *0000 should be invalid');
System.assertEquals('NOT_FOUND', notFound.errorCode, 'NPI *0000 should return NOT_FOUND');

// --- NPPES: transient failure path (NPI ending in 9999) ---
Boolean threw = false;
try {
    nppes.lookup('1239999999');
} catch (CalloutException e) {
    threw = true;
}
System.assertEquals(true, threw, 'NPI *9999 should throw CalloutException');

// --- PSV: submit returns a non-null job id and timestamp ---
// We need a real Provider Id to pass in, so insert and roll back.
Savepoint sp = Database.setSavepoint();
Provider__c temp = new Provider__c(NPI__c = '9999999998');
insert temp;
PsvSubmitResult submitResult = psv.submit(temp.Id);
System.assertNotEquals(null, submitResult.jobId, 'submit should return a jobId');
System.assert(submitResult.jobId.startsWith('PSV-'), 'jobId should use PSV- prefix');
System.assertNotEquals(null, submitResult.submittedAt, 'submit should stamp submittedAt');

// --- PSV: simulateCallback produces a PsvCallbackPayload with the same jobId ---
PsvCallbackPayload cb = psv.simulateCallback(submitResult.jobId, true, null);
System.assertEquals(submitResult.jobId, cb.jobId, 'callback jobId should round-trip');
System.assertEquals('PASS', cb.status, 'callback should be PASS when pass=true');
System.assertNotEquals(null, cb.completedAt, 'callback should stamp completedAt');

PsvCallbackPayload failCb = psv.simulateCallback(submitResult.jobId, false, 'Sanctioned');
System.assertEquals('FAIL', failCb.status, 'callback should be FAIL when pass=false');
System.assertEquals('Sanctioned', failCb.reason, 'callback should pass through reason');

Database.rollback(sp);

System.debug('=== architect-exam smoke test OK ===');

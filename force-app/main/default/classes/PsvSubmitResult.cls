/**
 * DTO returned from MockPsvService.submit(). The jobId is the handle the
 * candidate's design must correlate with the eventual async callback.
 */
public class PsvSubmitResult {
    public String jobId;
    public Datetime submittedAt;
}

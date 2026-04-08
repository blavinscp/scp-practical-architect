/**
 * DTO shape of the async PSV callback. Candidates wire their callback handler
 * (inbound REST, platform event consumer, scheduled poller, etc.) against
 * this contract so the rubric can compare implementations apples-to-apples.
 */
public class PsvCallbackPayload {
    public String jobId;
    public String status;
    public String reason;
    public Datetime completedAt;
}

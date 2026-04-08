/**
 * DTO returned from MockNppesService.lookup(). Models the shape a real NPPES
 * (CMS National Plan & Provider Enumeration) response would have after
 * unwrapping — it's the slice a credentialing workflow actually cares about.
 */
public class NppesResponse {
    public Boolean isValid;
    public String enumeration;
    public String fullName;
    public String primarySpecialty;
    public String errorCode;
}

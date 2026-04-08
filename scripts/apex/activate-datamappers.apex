// Activate the starter Data Mappers for the Architect practical exam.
//
// Activation for OmniDataTransform records is not deployable via source
// (the `active` element is ignored on deploy) and the Data Mapper Designer
// does not expose an Activate button for candidate-authored DRs in the
// current OmniStudio package. The supported fallback is DML on IsActive.
//
// This script is idempotent — re-running it is a no-op.

List<String> targetNames = new List<String>{
    'DRExtractProviderById',
    'DRLoadProvider'
};

List<OmniDataTransform> toActivate = [
    SELECT Id, Name, IsActive
    FROM OmniDataTransform
    WHERE Name IN :targetNames
    AND IsActive = false
];

if (toActivate.isEmpty()) {
    System.debug('All target Data Mappers already active (or not deployed). Nothing to do.');
    return;
}

for (OmniDataTransform dm : toActivate) {
    dm.IsActive = true;
}
update toActivate;

for (OmniDataTransform dm : toActivate) {
    System.debug('Activated Data Mapper: ' + dm.Name);
}

// Verify post-update state for every target name, whether we touched it or not.
Map<String, OmniDataTransform> byName = new Map<String, OmniDataTransform>();
for (OmniDataTransform dm : [
    SELECT Id, Name, IsActive
    FROM OmniDataTransform
    WHERE Name IN :targetNames
]) {
    byName.put(dm.Name, dm);
}

for (String n : targetNames) {
    if (!byName.containsKey(n)) {
        throw new System.AssertException('Data Mapper not found in org: ' + n + ' — deploy step may have failed.');
    }
    if (!byName.get(n).IsActive) {
        throw new System.AssertException('Data Mapper failed to activate: ' + n);
    }
}

System.debug('All starter Data Mappers are active.');

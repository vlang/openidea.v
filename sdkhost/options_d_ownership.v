module sdkhost

pub struct MaybeString implements IClone {
pub mut:
	value ?string
}

pub struct MaybeStrings implements IClone {
pub mut:
	value ?[]string
}

pub struct MaybeRepositoryStatus implements IClone {
pub mut:
	value ?RepositoryStatus
}

pub struct MaybeRepositoryInfo implements IClone {
pub mut:
	value ?RepositoryInfo
}

pub struct MaybeCommitDraft implements IClone {
pub mut:
	value ?CommitDraft
}

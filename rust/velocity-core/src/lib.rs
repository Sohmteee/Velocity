pub mod git;

pub use git::{
    commit, discard_file, get_current_branch, get_diff_stats, get_file_diff, get_recent_commits,
    get_repo_summary, get_status, get_status_entries, is_git_repo, list_branches, list_stashes,
    stage_all, stage_file, unstage_all, unstage_file, BranchSummary, DiffFileStat, DiffStats,
    OperationResult, RecentCommit, RepoSummary, StashSummary, StatusEntry, StatusKind,
    VelocityError, VelocityResult,
};

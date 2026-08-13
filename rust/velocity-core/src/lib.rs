pub mod git;

pub use git::{
    discard_file, get_current_branch, get_diff_stats, get_recent_commits, get_status, is_git_repo,
    stage_file, unstage_file, DiffFileStat, DiffStats, RecentCommit, VelocityError, VelocityResult,
};

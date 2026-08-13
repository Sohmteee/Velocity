use std::path::Path;
use std::process::Command;

use git2::{DiffOptions, Repository, Status, StatusOptions};
use serde::Serialize;
use thiserror::Error;

pub type VelocityResult<T> = Result<T, VelocityError>;

#[derive(Debug, Error)]
pub enum VelocityError {
    #[error("git error: {0}")]
    Git(#[from] git2::Error),
    #[error("io error: {0}")]
    Io(#[from] std::io::Error),
    #[error("git command failed: {0}")]
    GitCommand(String),
    #[error("invalid path: {0}")]
    InvalidPath(String),
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct RecentCommit {
    pub hash: String,
    pub author: String,
    pub email: String,
    pub username: String,
    pub date: String,
    pub message: String,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct DiffFileStat {
    pub file: String,
    pub insertions: usize,
    pub deletions: usize,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct DiffStats {
    pub files_changed: usize,
    pub insertions: usize,
    pub deletions: usize,
    pub files: Vec<DiffFileStat>,
}

pub fn is_git_repo(path: &str) -> VelocityResult<bool> {
    let path = Path::new(path);
    if !path.exists() {
        return Ok(false);
    }

    match Repository::open(path) {
        Ok(_) => Ok(true),
        Err(err) if err.code() == git2::ErrorCode::NotFound => Ok(false),
        Err(err) => Err(err.into()),
    }
}

pub fn get_current_branch(path: &str) -> VelocityResult<String> {
    let repo = Repository::open(path)?;
    if repo.is_empty()? {
        return Ok("main".to_string());
    }

    let head = repo.head()?;
    Ok(head.shorthand().unwrap_or("main").to_string())
}

pub fn get_recent_commits(path: &str, count: usize) -> VelocityResult<Vec<RecentCommit>> {
    let repo = Repository::open(path)?;
    if repo.is_empty()? {
        return Ok(Vec::new());
    }

    let mut walk = repo.revwalk()?;
    walk.push_head()?;

    let mut commits = Vec::new();
    for oid in walk.take(count) {
        let commit = repo.find_commit(oid?)?;
        let author = commit.author();
        let email = author.email().unwrap_or("").to_string();
        let name = author.name().unwrap_or("").to_string();
        let username = github_username_from_email(&email).unwrap_or_else(|| {
            email
                .split_once('@')
                .map(|(local, _)| local.to_string())
                .unwrap_or_else(|| name.clone())
        });
        let date = unix_seconds_to_rfc3339(commit.time().seconds());

        let full_hash = commit.id().to_string();
        commits.push(RecentCommit {
            hash: full_hash.chars().take(7).collect(),
            author: name,
            email,
            username,
            date,
            message: commit.message().unwrap_or("").trim().to_string(),
        });
    }

    Ok(commits)
}

pub fn get_status(path: &str) -> VelocityResult<Vec<String>> {
    let repo = Repository::open(path)?;
    let mut options = StatusOptions::new();
    options
        .include_untracked(true)
        .recurse_untracked_dirs(true)
        .renames_head_to_index(true)
        .renames_index_to_workdir(true);

    let statuses = repo.statuses(Some(&mut options))?;
    let mut lines = Vec::with_capacity(statuses.len());

    for entry in statuses.iter() {
        let status = entry.status();
        if status.contains(Status::IGNORED) {
            continue;
        }

        let path = status_path(entry);
        if path.is_empty() {
            continue;
        }

        if status.contains(Status::WT_NEW) && !has_index_status(status) {
            lines.push(format!("?? {path}"));
            continue;
        }

        if status.is_conflicted() {
            lines.push(format!("UU {path}"));
            continue;
        }

        let index = index_status_code(status);
        let worktree = worktree_status_code(status);
        lines.push(format!("{index}{worktree} {path}"));
    }

    Ok(lines)
}

pub fn get_diff_stats(path: &str) -> VelocityResult<DiffStats> {
    let repo = Repository::open(path)?;
    let mut options = DiffOptions::new();
    options.include_untracked(false);

    let diff = if repo.is_empty()? {
        let index = repo.index()?;
        repo.diff_index_to_workdir(Some(&index), Some(&mut options))?
    } else {
        let head = repo.head()?;
        let tree = head.peel_to_tree()?;
        repo.diff_tree_to_workdir_with_index(Some(&tree), Some(&mut options))?
    };

    let stats = diff.stats()?;
    let files = diff
        .deltas()
        .filter_map(|delta| {
            let path = delta
                .new_file()
                .path()
                .or_else(|| delta.old_file().path())?
                .to_string_lossy()
                .replace('\\', "/");

            Some(DiffFileStat {
                file: path,
                insertions: 0,
                deletions: 0,
            })
        })
        .collect();

    Ok(DiffStats {
        files_changed: stats.files_changed(),
        insertions: stats.insertions(),
        deletions: stats.deletions(),
        files,
    })
}

pub fn stage_file(repo_path: &str, file_path: &str) -> VelocityResult<()> {
    run_git(repo_path, &["add", "--", file_path])
}

pub fn unstage_file(repo_path: &str, file_path: &str) -> VelocityResult<()> {
    run_git(repo_path, &["restore", "--staged", "--", file_path])
}

pub fn discard_file(repo_path: &str, file_path: &str) -> VelocityResult<()> {
    run_git(repo_path, &["restore", "--", file_path])
}

fn run_git(repo_path: &str, args: &[&str]) -> VelocityResult<()> {
    let output = Command::new("git")
        .args(args)
        .current_dir(repo_path)
        .output()?;

    if output.status.success() {
        return Ok(());
    }

    let stderr = String::from_utf8_lossy(&output.stderr).trim().to_string();
    let stdout = String::from_utf8_lossy(&output.stdout).trim().to_string();
    let message = if stderr.is_empty() { stdout } else { stderr };
    Err(VelocityError::GitCommand(message))
}

fn github_username_from_email(email: &str) -> Option<String> {
    if !email.contains("@users.noreply.github.com") {
        return None;
    }
    let local = email.split('@').next()?;
    Some(
        local
            .split_once('+')
            .map(|(_, username)| username)
            .unwrap_or(local)
            .to_string(),
    )
}

fn status_path(entry: git2::StatusEntry<'_>) -> String {
    entry
        .head_to_index()
        .and_then(|delta| delta.new_file().path())
        .or_else(|| {
            entry
                .index_to_workdir()
                .and_then(|delta| delta.new_file().path())
        })
        .or_else(|| {
            entry
                .head_to_index()
                .and_then(|delta| delta.old_file().path())
        })
        .or_else(|| {
            entry
                .index_to_workdir()
                .and_then(|delta| delta.old_file().path())
        })
        .map(|path| path.to_string_lossy().replace('\\', "/"))
        .unwrap_or_default()
}

fn has_index_status(status: Status) -> bool {
    status.intersects(
        Status::INDEX_NEW
            | Status::INDEX_MODIFIED
            | Status::INDEX_DELETED
            | Status::INDEX_RENAMED
            | Status::INDEX_TYPECHANGE,
    )
}

fn index_status_code(status: Status) -> char {
    if status.contains(Status::INDEX_NEW) {
        'A'
    } else if status.contains(Status::INDEX_MODIFIED) {
        'M'
    } else if status.contains(Status::INDEX_DELETED) {
        'D'
    } else if status.contains(Status::INDEX_RENAMED) {
        'R'
    } else if status.contains(Status::INDEX_TYPECHANGE) {
        'T'
    } else {
        ' '
    }
}

fn worktree_status_code(status: Status) -> char {
    if status.contains(Status::WT_MODIFIED) {
        'M'
    } else if status.contains(Status::WT_DELETED) {
        'D'
    } else if status.contains(Status::WT_RENAMED) {
        'R'
    } else if status.contains(Status::WT_TYPECHANGE) {
        'T'
    } else if status.contains(Status::WT_NEW) {
        '?'
    } else {
        ' '
    }
}

fn unix_seconds_to_rfc3339(seconds: i64) -> String {
    let days = seconds.div_euclid(86_400);
    let seconds_of_day = seconds.rem_euclid(86_400);
    let (year, month, day) = civil_from_days(days);
    let hour = seconds_of_day / 3_600;
    let minute = (seconds_of_day % 3_600) / 60;
    let second = seconds_of_day % 60;
    format!("{year:04}-{month:02}-{day:02}T{hour:02}:{minute:02}:{second:02}Z")
}

fn civil_from_days(days_since_unix_epoch: i64) -> (i64, i64, i64) {
    let z = days_since_unix_epoch + 719_468;
    let era = if z >= 0 { z } else { z - 146_096 } / 146_097;
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365;
    let year = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let day = doy - (153 * mp + 2) / 5 + 1;
    let month = mp + if mp < 10 { 3 } else { -9 };
    let year = year + if month <= 2 { 1 } else { 0 };
    (year, month, day)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs;
    use tempfile::TempDir;

    fn git(dir: &Path, args: &[&str]) {
        let output = Command::new("git")
            .args(args)
            .current_dir(dir)
            .output()
            .expect("git command should run");
        assert!(
            output.status.success(),
            "git {:?} failed: {}",
            args,
            String::from_utf8_lossy(&output.stderr)
        );
    }

    fn repo() -> TempDir {
        let dir = TempDir::new().expect("tempdir");
        git(dir.path(), &["init"]);
        git(dir.path(), &["config", "user.email", "test@example.com"]);
        git(dir.path(), &["config", "user.name", "Test User"]);
        dir
    }

    fn commit_file(dir: &Path, name: &str, content: &str) {
        fs::write(dir.join(name), content).expect("write file");
        git(dir, &["add", name]);
        git(dir, &["commit", "-m", "initial"]);
    }

    #[test]
    fn detects_repo_and_branch() {
        let dir = repo();
        assert!(is_git_repo(dir.path().to_str().unwrap()).unwrap());
        assert_eq!(
            get_current_branch(dir.path().to_str().unwrap()).unwrap(),
            "main"
        );
    }

    #[test]
    fn returns_status_and_file_operations() {
        let dir = repo();
        commit_file(dir.path(), "tracked.txt", "one\n");
        fs::write(dir.path().join("tracked.txt"), "one\ntwo\n").expect("modify");

        let status = get_status(dir.path().to_str().unwrap()).unwrap();
        assert!(status.iter().any(|line| line.ends_with("tracked.txt")));

        stage_file(dir.path().to_str().unwrap(), "tracked.txt").unwrap();
        let staged = get_status(dir.path().to_str().unwrap()).unwrap();
        assert!(staged.iter().any(|line| line.starts_with("M ")));

        unstage_file(dir.path().to_str().unwrap(), "tracked.txt").unwrap();
        discard_file(dir.path().to_str().unwrap(), "tracked.txt").unwrap();
        assert!(get_status(dir.path().to_str().unwrap()).unwrap().is_empty());
    }

    #[test]
    fn returns_recent_commits_and_diff_stats() {
        let dir = repo();
        commit_file(dir.path(), "tracked.txt", "one\n");
        fs::write(dir.path().join("tracked.txt"), "one\ntwo\n").expect("modify");

        let commits = get_recent_commits(dir.path().to_str().unwrap(), 3).unwrap();
        assert_eq!(commits.len(), 1);
        assert_eq!(commits[0].message, "initial");

        let stats = get_diff_stats(dir.path().to_str().unwrap()).unwrap();
        assert_eq!(stats.files_changed, 1);
        assert!(stats.insertions >= 1);
    }
}

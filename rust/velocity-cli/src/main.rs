mod tui;

use std::{env, process};

fn main() {
    if let Err(error) = run() {
        eprintln!("{error}");
        process::exit(1);
    }
}

fn run() -> Result<(), Box<dyn std::error::Error>> {
    let args = env::args().skip(1).collect::<Vec<_>>();
    let command = args.first().map(String::as_str).unwrap_or("tui");

    match command {
        "tui" => {
            let path = args.get(1).cloned().unwrap_or_else(|| ".".to_string());
            tui::run(&path)?;
        }
        "status" => {
            let path = args.get(1).cloned().unwrap_or_else(|| ".".to_string());
            for entry in velocity_core::get_status_entries(&path)? {
                println!("{} {}", entry.raw, format_kind(&entry.kind));
            }
        }
        "commits" => {
            let path = args.get(1).cloned().unwrap_or_else(|| ".".to_string());
            let count = args
                .get(2)
                .and_then(|value| value.parse::<usize>().ok())
                .unwrap_or(10);
            for commit in velocity_core::get_recent_commits(&path, count)? {
                println!("{}  {}  {}", commit.hash, commit.date, commit.message);
            }
        }
        "diff-stats" => {
            let path = args.get(1).cloned().unwrap_or_else(|| ".".to_string());
            let stats = velocity_core::get_diff_stats(&path)?;
            println!(
                "{} files changed, {} insertions, {} deletions",
                stats.files_changed, stats.insertions, stats.deletions
            );
            for file in stats.files {
                println!("{} +{} -{}", file.file, file.insertions, file.deletions);
            }
        }
        "--help" | "-h" | "help" => print_help(),
        path => tui::run(path)?,
    }

    Ok(())
}

fn print_help() {
    println!("Velocity CLI");
    println!();
    println!("Usage:");
    println!("  velocity-cli tui <repo>");
    println!("  velocity-cli status <repo>");
    println!("  velocity-cli commits <repo> [count]");
    println!("  velocity-cli diff-stats <repo>");
    println!();
    println!("If no subcommand is provided, Velocity opens the TUI for the current directory.");
}

fn format_kind(kind: &velocity_core::StatusKind) -> &'static str {
    match kind {
        velocity_core::StatusKind::Staged => "staged",
        velocity_core::StatusKind::Unstaged => "unstaged",
        velocity_core::StatusKind::Untracked => "untracked",
        velocity_core::StatusKind::Conflicted => "conflicted",
    }
}

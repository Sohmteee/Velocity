use std::env;

fn main() {
    let path = env::args().nth(1).unwrap_or_else(|| ".".to_string());
    match velocity_core::get_current_branch(&path) {
        Ok(branch) => {
            println!("Velocity CLI");
            println!("repo: {path}");
            println!("branch: {branch}");
        }
        Err(error) => {
            eprintln!("Velocity CLI could not open repo '{path}': {error}");
            std::process::exit(1);
        }
    }
}

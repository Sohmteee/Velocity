use std::{io::stdout, time::Duration};

use crossterm::{
    event::{self, Event, KeyCode, KeyEvent, KeyEventKind, KeyModifiers},
    execute,
    terminal::{disable_raw_mode, enable_raw_mode, EnterAlternateScreen, LeaveAlternateScreen},
};
use ratatui::{
    backend::CrosstermBackend,
    layout::{Alignment, Constraint, Direction, Layout, Rect},
    style::{Color, Modifier, Style},
    text::{Line, Span},
    widgets::{Block, Borders, Clear, List, ListItem, Paragraph, Wrap},
    Frame, Terminal,
};
use velocity_core::{
    self, BranchSummary, RecentCommit, RepoSummary, StashSummary, StatusEntry, StatusKind,
    VelocityResult,
};

const PANELS: [Panel; 5] = [
    Panel::Changes,
    Panel::Commits,
    Panel::Branches,
    Panel::Stashes,
    Panel::Logs,
];

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Panel {
    Changes,
    Commits,
    Branches,
    Stashes,
    Logs,
}

impl Panel {
    fn title(self) -> &'static str {
        match self {
            Self::Changes => "Changes",
            Self::Commits => "Commits",
            Self::Branches => "Branches",
            Self::Stashes => "Stashes",
            Self::Logs => "Logs",
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum ConfirmLevel {
    Destructive,
    History,
}

#[derive(Debug, Clone)]
struct TuiSettings {
    confirm_destructive: bool,
    confirm_history: bool,
}

impl TuiSettings {
    fn from_env() -> Self {
        match std::env::var("VELOCITY_TUI_CONFIRM")
            .unwrap_or_else(|_| "all".to_string())
            .to_lowercase()
            .as_str()
        {
            "never" | "off" | "false" => Self {
                confirm_destructive: false,
                confirm_history: false,
            },
            "destructive" => Self {
                confirm_destructive: true,
                confirm_history: false,
            },
            "history" => Self {
                confirm_destructive: false,
                confirm_history: true,
            },
            _ => Self {
                confirm_destructive: true,
                confirm_history: true,
            },
        }
    }

    fn should_confirm(&self, level: ConfirmLevel) -> bool {
        match level {
            ConfirmLevel::Destructive => self.confirm_destructive,
            ConfirmLevel::History => self.confirm_history,
        }
    }
}

#[derive(Debug, Clone)]
enum ConfirmAction {
    DiscardFile(String),
    Commit(String),
}

impl ConfirmAction {
    fn title(&self) -> &'static str {
        match self {
            Self::DiscardFile(_) => "Discard file changes?",
            Self::Commit(_) => "Create commit?",
        }
    }

    fn body(&self) -> String {
        match self {
            Self::DiscardFile(path) => {
                format!("This will discard working-tree changes in:\n\n{path}")
            }
            Self::Commit(message) => format!("Commit staged changes with message:\n\n{message}"),
        }
    }
}

#[derive(Debug, Clone)]
enum InputMode {
    CommitMessage(String),
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Action {
    Refresh,
    StageSelected,
    UnstageSelected,
    DiscardSelected,
    StageAll,
    UnstageAll,
    Commit,
    Panel(Panel),
    Quit,
}

impl Action {
    fn label(self) -> &'static str {
        match self {
            Self::Refresh => "Refresh repository",
            Self::StageSelected => "Stage selected file",
            Self::UnstageSelected => "Unstage selected file",
            Self::DiscardSelected => "Discard selected file changes",
            Self::StageAll => "Stage all changes",
            Self::UnstageAll => "Unstage all changes",
            Self::Commit => "Commit staged changes",
            Self::Panel(panel) => panel.title(),
            Self::Quit => "Quit Velocity",
        }
    }
}

#[derive(Debug, Clone)]
struct CommandPalette {
    query: String,
    selected: usize,
}

#[derive(Debug)]
struct App {
    repo_path: String,
    summary: Option<RepoSummary>,
    statuses: Vec<StatusEntry>,
    commits: Vec<RecentCommit>,
    branches: Vec<BranchSummary>,
    stashes: Vec<StashSummary>,
    logs: Vec<String>,
    selected_panel: Panel,
    selected_change: usize,
    selected_commit: usize,
    selected_branch: usize,
    selected_stash: usize,
    palette: Option<CommandPalette>,
    confirm: Option<ConfirmAction>,
    input: Option<InputMode>,
    settings: TuiSettings,
    should_quit: bool,
}

impl App {
    fn new(repo_path: &str) -> Self {
        let mut app = Self {
            repo_path: repo_path.to_string(),
            summary: None,
            statuses: Vec::new(),
            commits: Vec::new(),
            branches: Vec::new(),
            stashes: Vec::new(),
            logs: vec!["Velocity TUI started".to_string()],
            selected_panel: Panel::Changes,
            selected_change: 0,
            selected_commit: 0,
            selected_branch: 0,
            selected_stash: 0,
            palette: None,
            confirm: None,
            input: None,
            settings: TuiSettings::from_env(),
            should_quit: false,
        };
        app.refresh();
        app
    }

    fn refresh(&mut self) {
        match self.try_refresh() {
            Ok(()) => self.push_log("Repository refreshed"),
            Err(error) => self.push_log(format!("Refresh failed: {error}")),
        }
    }

    fn try_refresh(&mut self) -> VelocityResult<()> {
        self.summary = Some(velocity_core::get_repo_summary(&self.repo_path)?);
        self.statuses = velocity_core::get_status_entries(&self.repo_path)?;
        self.commits = velocity_core::get_recent_commits(&self.repo_path, 25)?;
        self.branches = velocity_core::list_branches(&self.repo_path)?;
        self.stashes = velocity_core::list_stashes(&self.repo_path)?;
        self.clamp_selections();
        Ok(())
    }

    fn clamp_selections(&mut self) {
        self.selected_change = clamp_index(self.selected_change, self.statuses.len());
        self.selected_commit = clamp_index(self.selected_commit, self.commits.len());
        self.selected_branch = clamp_index(self.selected_branch, self.branches.len());
        self.selected_stash = clamp_index(self.selected_stash, self.stashes.len());
    }

    fn push_log(&mut self, message: impl Into<String>) {
        self.logs.push(message.into());
        if self.logs.len() > 200 {
            self.logs.remove(0);
        }
    }

    fn selected_status(&self) -> Option<&StatusEntry> {
        self.statuses.get(self.selected_change)
    }

    fn selected_status_diff(&self) -> String {
        let Some(entry) = self.selected_status() else {
            return "No file selected".to_string();
        };
        if entry.kind == StatusKind::Untracked {
            return "Untracked file: no diff is available until it is staged.".to_string();
        }
        let staged = entry.kind == StatusKind::Staged;
        match velocity_core::get_file_diff(&self.repo_path, &entry.path, staged) {
            Ok(diff) if !diff.trim().is_empty() => diff,
            Ok(_) => "No diff output for selected file.".to_string(),
            Err(error) => format!("Could not load diff: {error}"),
        }
    }

    fn move_selection(&mut self, delta: isize) {
        let len = match self.selected_panel {
            Panel::Changes => self.statuses.len(),
            Panel::Commits => self.commits.len(),
            Panel::Branches => self.branches.len(),
            Panel::Stashes => self.stashes.len(),
            Panel::Logs => self.logs.len(),
        };
        if len == 0 {
            return;
        }
        let current = match self.selected_panel {
            Panel::Changes => &mut self.selected_change,
            Panel::Commits => &mut self.selected_commit,
            Panel::Branches => &mut self.selected_branch,
            Panel::Stashes => &mut self.selected_stash,
            Panel::Logs => return,
        };
        let next = (*current as isize + delta).clamp(0, (len - 1) as isize);
        *current = next as usize;
    }

    fn next_panel(&mut self) {
        let index = PANELS
            .iter()
            .position(|panel| *panel == self.selected_panel)
            .unwrap_or(0);
        self.selected_panel = PANELS[(index + 1) % PANELS.len()];
    }

    fn set_panel(&mut self, panel: Panel) {
        self.selected_panel = panel;
    }

    fn open_palette(&mut self) {
        self.palette = Some(CommandPalette {
            query: String::new(),
            selected: 0,
        });
    }

    fn filtered_actions(&self) -> Vec<Action> {
        let actions = vec![
            Action::Refresh,
            Action::StageSelected,
            Action::UnstageSelected,
            Action::DiscardSelected,
            Action::StageAll,
            Action::UnstageAll,
            Action::Commit,
            Action::Panel(Panel::Changes),
            Action::Panel(Panel::Commits),
            Action::Panel(Panel::Branches),
            Action::Panel(Panel::Stashes),
            Action::Panel(Panel::Logs),
            Action::Quit,
        ];
        let Some(palette) = &self.palette else {
            return actions;
        };
        if palette.query.trim().is_empty() {
            return actions;
        }
        let query = palette.query.to_lowercase();
        actions
            .into_iter()
            .filter(|action| fuzzy_match(&query, &action.label().to_lowercase()))
            .collect()
    }

    fn execute_action(&mut self, action: Action) {
        self.palette = None;
        match action {
            Action::Refresh => self.refresh(),
            Action::StageSelected => self.stage_selected(),
            Action::UnstageSelected => self.unstage_selected(),
            Action::DiscardSelected => self.discard_selected(),
            Action::StageAll => self.stage_all(),
            Action::UnstageAll => self.unstage_all(),
            Action::Commit => self.input = Some(InputMode::CommitMessage(String::new())),
            Action::Panel(panel) => self.set_panel(panel),
            Action::Quit => self.should_quit = true,
        }
    }

    fn stage_selected(&mut self) {
        let Some(entry) = self.selected_status().cloned() else {
            self.push_log("No file selected");
            return;
        };
        match velocity_core::stage_file(&self.repo_path, &entry.path) {
            Ok(()) => {
                self.push_log(format!("Staged {}", entry.path));
                self.refresh();
            }
            Err(error) => self.push_log(format!("Stage failed: {error}")),
        }
    }

    fn unstage_selected(&mut self) {
        let Some(entry) = self.selected_status().cloned() else {
            self.push_log("No file selected");
            return;
        };
        match velocity_core::unstage_file(&self.repo_path, &entry.path) {
            Ok(()) => {
                self.push_log(format!("Unstaged {}", entry.path));
                self.refresh();
            }
            Err(error) => self.push_log(format!("Unstage failed: {error}")),
        }
    }

    fn discard_selected(&mut self) {
        let Some(entry) = self.selected_status().cloned() else {
            self.push_log("No file selected");
            return;
        };
        if entry.kind == StatusKind::Staged {
            self.push_log("Unstage staged files before discarding");
            return;
        }
        let action = ConfirmAction::DiscardFile(entry.path);
        if self.settings.should_confirm(ConfirmLevel::Destructive) {
            self.confirm = Some(action);
        } else {
            self.run_confirmed(action);
        }
    }

    fn stage_all(&mut self) {
        match velocity_core::stage_all(&self.repo_path) {
            Ok(result) => {
                self.push_log(result.message);
                self.refresh();
            }
            Err(error) => self.push_log(format!("Stage all failed: {error}")),
        }
    }

    fn unstage_all(&mut self) {
        match velocity_core::unstage_all(&self.repo_path) {
            Ok(result) => {
                self.push_log(result.message);
                self.refresh();
            }
            Err(error) => self.push_log(format!("Unstage all failed: {error}")),
        }
    }

    fn run_confirmed(&mut self, action: ConfirmAction) {
        match action {
            ConfirmAction::DiscardFile(path) => {
                match velocity_core::discard_file(&self.repo_path, &path) {
                    Ok(()) => {
                        self.push_log(format!("Discarded {path}"));
                        self.refresh();
                    }
                    Err(error) => self.push_log(format!("Discard failed: {error}")),
                }
            }
            ConfirmAction::Commit(message) => {
                match velocity_core::commit(&self.repo_path, &message) {
                    Ok(result) => {
                        self.push_log(result.message);
                        self.refresh();
                    }
                    Err(error) => self.push_log(format!("Commit failed: {error}")),
                }
            }
        }
    }
}

pub fn run(repo_path: &str) -> Result<(), Box<dyn std::error::Error>> {
    enable_raw_mode()?;
    let mut stdout = stdout();
    execute!(stdout, EnterAlternateScreen)?;
    let backend = CrosstermBackend::new(stdout);
    let mut terminal = Terminal::new(backend)?;
    let result = run_app(&mut terminal, App::new(repo_path));
    disable_raw_mode()?;
    execute!(terminal.backend_mut(), LeaveAlternateScreen)?;
    terminal.show_cursor()?;
    result
}

fn run_app<B: ratatui::backend::Backend>(
    terminal: &mut Terminal<B>,
    mut app: App,
) -> Result<(), Box<dyn std::error::Error>>
where
    <B as ratatui::backend::Backend>::Error: 'static,
{
    loop {
        terminal.draw(|frame| draw(frame, &app))?;
        if app.should_quit {
            break;
        }
        if event::poll(Duration::from_millis(200))? {
            if let Event::Key(key) = event::read()? {
                if key.kind == KeyEventKind::Press {
                    handle_key(&mut app, key);
                }
            }
        }
    }
    Ok(())
}

fn handle_key(app: &mut App, key: KeyEvent) {
    if app.confirm.is_some() {
        handle_confirm_key(app, key);
        return;
    }
    if app.input.is_some() {
        handle_input_key(app, key);
        return;
    }
    if app.palette.is_some() {
        handle_palette_key(app, key);
        return;
    }

    match key.code {
        KeyCode::Char('q') => app.should_quit = true,
        KeyCode::Char('p') if key.modifiers.contains(KeyModifiers::CONTROL) => app.open_palette(),
        KeyCode::F(1) => app.open_palette(),
        KeyCode::Tab => app.next_panel(),
        KeyCode::Char('1') => app.set_panel(Panel::Changes),
        KeyCode::Char('2') => app.set_panel(Panel::Commits),
        KeyCode::Char('3') => app.set_panel(Panel::Branches),
        KeyCode::Char('4') => app.set_panel(Panel::Stashes),
        KeyCode::Char('5') => app.set_panel(Panel::Logs),
        KeyCode::Down | KeyCode::Char('j') => app.move_selection(1),
        KeyCode::Up | KeyCode::Char('k') => app.move_selection(-1),
        KeyCode::Char('r') => app.refresh(),
        KeyCode::Char('s') => app.stage_selected(),
        KeyCode::Char('u') => app.unstage_selected(),
        KeyCode::Char('d') => app.discard_selected(),
        KeyCode::Char('a') => app.stage_all(),
        KeyCode::Char('U') => app.unstage_all(),
        KeyCode::Char('c') => app.input = Some(InputMode::CommitMessage(String::new())),
        _ => {}
    }
}

fn handle_confirm_key(app: &mut App, key: KeyEvent) {
    match key.code {
        KeyCode::Char('y') | KeyCode::Enter => {
            if let Some(action) = app.confirm.take() {
                app.run_confirmed(action);
            }
        }
        KeyCode::Char('n') | KeyCode::Esc => {
            app.confirm = None;
            app.push_log("Action cancelled");
        }
        _ => {}
    }
}

fn handle_input_key(app: &mut App, key: KeyEvent) {
    let Some(InputMode::CommitMessage(value)) = &mut app.input else {
        return;
    };
    match key.code {
        KeyCode::Esc => {
            app.input = None;
            app.push_log("Commit cancelled");
        }
        KeyCode::Enter => {
            let message = value.trim().to_string();
            app.input = None;
            if message.is_empty() {
                app.push_log("Commit message is empty");
                return;
            }
            let action = ConfirmAction::Commit(message);
            if app.settings.should_confirm(ConfirmLevel::History) {
                app.confirm = Some(action);
            } else {
                app.run_confirmed(action);
            }
        }
        KeyCode::Backspace => {
            value.pop();
        }
        KeyCode::Char(char) => value.push(char),
        _ => {}
    }
}

fn handle_palette_key(app: &mut App, key: KeyEvent) {
    match key.code {
        KeyCode::Esc => app.palette = None,
        KeyCode::Enter => {
            let actions = app.filtered_actions();
            let selected = app
                .palette
                .as_ref()
                .map(|palette| palette.selected)
                .unwrap_or(0);
            if let Some(action) = actions.get(selected).copied() {
                app.execute_action(action);
            }
        }
        KeyCode::Down | KeyCode::Char('j') => {
            let len = app.filtered_actions().len();
            if let Some(palette) = &mut app.palette {
                palette.selected = clamp_index(palette.selected + 1, len);
            }
        }
        KeyCode::Up | KeyCode::Char('k') => {
            if let Some(palette) = &mut app.palette {
                palette.selected = palette.selected.saturating_sub(1);
            }
        }
        KeyCode::Backspace => {
            if let Some(palette) = &mut app.palette {
                palette.query.pop();
                palette.selected = 0;
            }
        }
        KeyCode::Char(char) => {
            if let Some(palette) = &mut app.palette {
                palette.query.push(char);
                palette.selected = 0;
            }
        }
        _ => {}
    }
}

fn draw(frame: &mut Frame<'_>, app: &App) {
    let area = frame.area();
    let shell = Layout::default()
        .direction(Direction::Vertical)
        .constraints([
            Constraint::Length(3),
            Constraint::Min(10),
            Constraint::Length(3),
        ])
        .split(area);

    draw_top_bar(frame, app, shell[0]);
    draw_body(frame, app, shell[1]);
    draw_footer(frame, app, shell[2]);

    if app.palette.is_some() {
        draw_palette(frame, app, centered_rect(70, 55, area));
    }
    if let Some(confirm) = &app.confirm {
        draw_confirm(frame, confirm, centered_rect(58, 36, area));
    }
    if let Some(input) = &app.input {
        draw_input(frame, input, centered_rect(62, 28, area));
    }
}

fn draw_top_bar(frame: &mut Frame<'_>, app: &App, area: Rect) {
    let summary = app.summary.as_ref();
    let title = summary
        .map(|summary| summary.name.as_str())
        .unwrap_or("Velocity");
    let branch = summary
        .map(|summary| summary.branch.as_str())
        .unwrap_or("unknown");
    let state = summary
        .map(|summary| {
            if summary.is_clean {
                "clean".to_string()
            } else {
                format!(
                    "{} changes (+{} -{})",
                    summary.changes, summary.insertions, summary.deletions
                )
            }
        })
        .unwrap_or_else(|| "loading".to_string());

    let line = Line::from(vec![
        Span::styled(
            " Velocity ",
            Style::default().fg(Color::Black).bg(Color::Cyan),
        ),
        Span::raw("  "),
        Span::styled(
            title,
            Style::default()
                .fg(Color::White)
                .add_modifier(Modifier::BOLD),
        ),
        Span::raw("  "),
        Span::styled(
            format!("branch {branch}"),
            Style::default().fg(Color::Yellow),
        ),
        Span::raw("  "),
        Span::styled(state, Style::default().fg(Color::Green)),
        Span::raw("  "),
        Span::styled("ahead/behind: --/--", Style::default().fg(Color::DarkGray)),
    ]);
    frame.render_widget(
        Paragraph::new(line).block(Block::default().borders(Borders::BOTTOM)),
        area,
    );
}

fn draw_body(frame: &mut Frame<'_>, app: &App, area: Rect) {
    let horizontal = Layout::default()
        .direction(Direction::Horizontal)
        .constraints([
            Constraint::Length(24),
            Constraint::Percentage(48),
            Constraint::Percentage(52),
        ])
        .split(area);

    draw_nav(frame, app, horizontal[0]);
    draw_main_panel(frame, app, horizontal[1]);
    draw_detail_panel(frame, app, horizontal[2]);
}

fn draw_nav(frame: &mut Frame<'_>, app: &App, area: Rect) {
    let items = PANELS
        .iter()
        .enumerate()
        .map(|(index, panel)| {
            let selected = *panel == app.selected_panel;
            let count = match panel {
                Panel::Changes => app.statuses.len(),
                Panel::Commits => app.commits.len(),
                Panel::Branches => app.branches.len(),
                Panel::Stashes => app.stashes.len(),
                Panel::Logs => app.logs.len(),
            };
            let style = if selected {
                Style::default().fg(Color::Black).bg(Color::Cyan)
            } else {
                Style::default().fg(Color::Gray)
            };
            ListItem::new(Line::from(vec![
                Span::raw(format!("{} ", index + 1)),
                Span::styled(panel.title(), style),
                Span::styled(format!("  {count}"), Style::default().fg(Color::DarkGray)),
            ]))
        })
        .collect::<Vec<_>>();
    let widget = List::new(items).block(Block::default().title("Navigation").borders(Borders::ALL));
    frame.render_widget(widget, area);
}

fn draw_main_panel(frame: &mut Frame<'_>, app: &App, area: Rect) {
    match app.selected_panel {
        Panel::Changes => draw_changes(frame, app, area),
        Panel::Commits => draw_commits(frame, app, area),
        Panel::Branches => draw_branches(frame, app, area),
        Panel::Stashes => draw_stashes(frame, app, area),
        Panel::Logs => draw_logs(frame, app, area),
    }
}

fn draw_changes(frame: &mut Frame<'_>, app: &App, area: Rect) {
    let items = if app.statuses.is_empty() {
        vec![ListItem::new("Working tree clean")]
    } else {
        app.statuses
            .iter()
            .enumerate()
            .map(|(index, entry)| {
                let selected = index == app.selected_change;
                let style = status_style(&entry.kind, selected);
                ListItem::new(Line::from(vec![
                    Span::styled(kind_label(&entry.kind), style),
                    Span::raw(" "),
                    Span::styled(&entry.path, style),
                ]))
            })
            .collect()
    };
    frame.render_widget(
        List::new(items).block(Block::default().title("Changes").borders(Borders::ALL)),
        area,
    );
}

fn draw_commits(frame: &mut Frame<'_>, app: &App, area: Rect) {
    let items = if app.commits.is_empty() {
        vec![ListItem::new("No commits")]
    } else {
        app.commits
            .iter()
            .enumerate()
            .map(|(index, commit)| {
                let style = selected_style(index == app.selected_commit);
                ListItem::new(Line::from(vec![
                    Span::styled(&commit.hash, Style::default().fg(Color::Yellow)),
                    Span::raw(" "),
                    Span::styled(&commit.message, style),
                ]))
            })
            .collect()
    };
    frame.render_widget(
        List::new(items).block(
            Block::default()
                .title("Recent Commits")
                .borders(Borders::ALL),
        ),
        area,
    );
}

fn draw_branches(frame: &mut Frame<'_>, app: &App, area: Rect) {
    let items = if app.branches.is_empty() {
        vec![ListItem::new("No branches")]
    } else {
        app.branches
            .iter()
            .enumerate()
            .map(|(index, branch)| {
                let style = selected_style(index == app.selected_branch);
                let marker = if branch.is_current { "* " } else { "  " };
                let remote = if branch.is_remote { " remote" } else { "" };
                ListItem::new(Line::from(vec![
                    Span::styled(marker, Style::default().fg(Color::Green)),
                    Span::styled(&branch.name, style),
                    Span::styled(remote, Style::default().fg(Color::DarkGray)),
                ]))
            })
            .collect()
    };
    frame.render_widget(
        List::new(items).block(Block::default().title("Branches").borders(Borders::ALL)),
        area,
    );
}

fn draw_stashes(frame: &mut Frame<'_>, app: &App, area: Rect) {
    let items = if app.stashes.is_empty() {
        vec![ListItem::new("No stashes")]
    } else {
        app.stashes
            .iter()
            .enumerate()
            .map(|(index, stash)| {
                let style = selected_style(index == app.selected_stash);
                ListItem::new(Line::from(vec![
                    Span::styled(&stash.index, Style::default().fg(Color::Yellow)),
                    Span::raw(" "),
                    Span::styled(&stash.message, style),
                    Span::styled(
                        format!("  {}", stash.time_ago),
                        Style::default().fg(Color::DarkGray),
                    ),
                ]))
            })
            .collect()
    };
    frame.render_widget(
        List::new(items).block(Block::default().title("Stashes").borders(Borders::ALL)),
        area,
    );
}

fn draw_logs(frame: &mut Frame<'_>, app: &App, area: Rect) {
    let lines = app
        .logs
        .iter()
        .rev()
        .take(area.height.saturating_sub(2) as usize)
        .rev()
        .cloned()
        .collect::<Vec<_>>();
    frame.render_widget(
        Paragraph::new(lines.join("\n"))
            .block(
                Block::default()
                    .title("Operation Log")
                    .borders(Borders::ALL),
            )
            .wrap(Wrap { trim: false }),
        area,
    );
}

fn draw_detail_panel(frame: &mut Frame<'_>, app: &App, area: Rect) {
    let vertical = Layout::default()
        .direction(Direction::Vertical)
        .constraints([Constraint::Percentage(68), Constraint::Percentage(32)])
        .split(area);

    let details = match app.selected_panel {
        Panel::Changes => app.selected_status_diff(),
        Panel::Commits => app
            .commits
            .get(app.selected_commit)
            .map(|commit| {
                format!(
                    "{}\n{}\n{}\n\n{}",
                    commit.hash, commit.author, commit.date, commit.message
                )
            })
            .unwrap_or_else(|| "No commit selected".to_string()),
        Panel::Branches => app
            .branches
            .get(app.selected_branch)
            .map(|branch| {
                format!(
                    "{}\ncurrent: {}\nremote: {}\n\nBranch switching is reserved for the next TUI milestone.",
                    branch.name, branch.is_current, branch.is_remote
                )
            })
            .unwrap_or_else(|| "No branch selected".to_string()),
        Panel::Stashes => app
            .stashes
            .get(app.selected_stash)
            .map(|stash| format!("{}\n{}\n{}", stash.index, stash.message, stash.time_ago))
            .unwrap_or_else(|| "No stash selected".to_string()),
        Panel::Logs => "Use r to refresh, Ctrl+P/F1 for commands, q to quit.".to_string(),
    };
    frame.render_widget(
        Paragraph::new(details)
            .block(Block::default().title("Details").borders(Borders::ALL))
            .wrap(Wrap { trim: false }),
        vertical[0],
    );

    let log_preview = app
        .logs
        .iter()
        .rev()
        .take(vertical[1].height.saturating_sub(2) as usize)
        .rev()
        .cloned()
        .collect::<Vec<_>>()
        .join("\n");
    frame.render_widget(
        Paragraph::new(log_preview).block(Block::default().title("Log").borders(Borders::ALL)),
        vertical[1],
    );
}

fn draw_footer(frame: &mut Frame<'_>, app: &App, area: Rect) {
    let mode = if app.palette.is_some() {
        "palette"
    } else if app.confirm.is_some() {
        "confirm"
    } else if app.input.is_some() {
        "input"
    } else {
        "normal"
    };
    let text = format!(
        " mode: {mode}  Tab panel  j/k select  r refresh  s stage  u unstage  d discard  a stage-all  c commit  Ctrl+P commands  q quit "
    );
    frame.render_widget(
        Paragraph::new(text)
            .style(Style::default().fg(Color::Gray))
            .block(Block::default().borders(Borders::TOP)),
        area,
    );
}

fn draw_palette(frame: &mut Frame<'_>, app: &App, area: Rect) {
    frame.render_widget(Clear, area);
    let chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([Constraint::Length(3), Constraint::Min(4)])
        .split(area);
    let palette = app.palette.as_ref().expect("palette visible");
    frame.render_widget(
        Paragraph::new(palette.query.as_str()).block(
            Block::default()
                .title("Command Palette")
                .borders(Borders::ALL),
        ),
        chunks[0],
    );
    let actions = app.filtered_actions();
    let items = actions
        .iter()
        .enumerate()
        .map(|(index, action)| {
            let style = selected_style(index == palette.selected);
            ListItem::new(Span::styled(action.label(), style))
        })
        .collect::<Vec<_>>();
    frame.render_widget(
        List::new(items).block(Block::default().borders(Borders::ALL)),
        chunks[1],
    );
}

fn draw_confirm(frame: &mut Frame<'_>, confirm: &ConfirmAction, area: Rect) {
    frame.render_widget(Clear, area);
    let text = format!(
        "{}\n\n{}\n\nEnter/y confirm   Esc/n cancel",
        confirm.title(),
        confirm.body()
    );
    frame.render_widget(
        Paragraph::new(text)
            .alignment(Alignment::Left)
            .block(Block::default().title("Confirm").borders(Borders::ALL))
            .wrap(Wrap { trim: false }),
        area,
    );
}

fn draw_input(frame: &mut Frame<'_>, input: &InputMode, area: Rect) {
    frame.render_widget(Clear, area);
    let InputMode::CommitMessage(value) = input;
    let text = format!("{value}\n\nEnter continue   Esc cancel");
    frame.render_widget(
        Paragraph::new(text).block(
            Block::default()
                .title("Commit message")
                .borders(Borders::ALL),
        ),
        area,
    );
}

fn selected_style(selected: bool) -> Style {
    if selected {
        Style::default().fg(Color::Black).bg(Color::Cyan)
    } else {
        Style::default().fg(Color::White)
    }
}

fn status_style(kind: &StatusKind, selected: bool) -> Style {
    let color = match kind {
        StatusKind::Staged => Color::Green,
        StatusKind::Unstaged => Color::Yellow,
        StatusKind::Untracked => Color::Blue,
        StatusKind::Conflicted => Color::Red,
    };
    if selected {
        Style::default().fg(Color::Black).bg(color)
    } else {
        Style::default().fg(color)
    }
}

fn kind_label(kind: &StatusKind) -> &'static str {
    match kind {
        StatusKind::Staged => "staged   ",
        StatusKind::Unstaged => "unstaged ",
        StatusKind::Untracked => "untracked",
        StatusKind::Conflicted => "conflict ",
    }
}

fn centered_rect(percent_x: u16, percent_y: u16, area: Rect) -> Rect {
    let vertical = Layout::default()
        .direction(Direction::Vertical)
        .constraints([
            Constraint::Percentage((100 - percent_y) / 2),
            Constraint::Percentage(percent_y),
            Constraint::Percentage((100 - percent_y) / 2),
        ])
        .split(area);
    Layout::default()
        .direction(Direction::Horizontal)
        .constraints([
            Constraint::Percentage((100 - percent_x) / 2),
            Constraint::Percentage(percent_x),
            Constraint::Percentage((100 - percent_x) / 2),
        ])
        .split(vertical[1])[1]
}

fn clamp_index(index: usize, len: usize) -> usize {
    if len == 0 {
        0
    } else {
        index.min(len - 1)
    }
}

fn fuzzy_match(query: &str, target: &str) -> bool {
    if query.is_empty() {
        return true;
    }
    let mut chars = query.chars();
    let Some(mut needle) = chars.next() else {
        return true;
    };
    for char in target.chars() {
        if char == needle {
            if let Some(next) = chars.next() {
                needle = next;
            } else {
                return true;
            }
        }
    }
    false
}

#[cfg(test)]
fn render_for_test(app: &App, width: u16, height: u16) -> String {
    use ratatui::backend::TestBackend;

    let backend = TestBackend::new(width, height);
    let mut terminal = Terminal::new(backend).expect("terminal");
    terminal.draw(|frame| draw(frame, app)).expect("draw");
    buffer_to_string(terminal.backend().buffer())
}

#[cfg(test)]
fn buffer_to_string(buffer: &ratatui::buffer::Buffer) -> String {
    let mut lines = Vec::new();
    for y in 0..buffer.area.height {
        let mut line = String::new();
        for x in 0..buffer.area.width {
            line.push_str(buffer[(x, y)].symbol());
        }
        lines.push(line.trim_end().to_string());
    }
    lines.join("\n")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fuzzy_match_uses_ordered_letters() {
        assert!(fuzzy_match("sa", "stage all changes"));
        assert!(!fuzzy_match("zz", "stage all changes"));
    }

    #[test]
    fn movement_is_clamped() {
        let mut app = App::new(".");
        app.statuses.clear();
        app.statuses.push(StatusEntry {
            raw: " M file.txt".to_string(),
            path: "file.txt".to_string(),
            index_status: ' ',
            worktree_status: 'M',
            kind: StatusKind::Unstaged,
        });
        app.move_selection(10);
        assert_eq!(app.selected_change, 0);
    }

    #[test]
    fn render_contains_expected_shell() {
        let app = App::new(".");
        let rendered = render_for_test(&app, 120, 40);
        assert!(rendered.contains("Velocity"));
        assert!(rendered.contains("Navigation"));
        assert!(rendered.contains("Details"));
    }
}

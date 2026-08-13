use std::ffi::{CStr, CString};
use std::os::raw::c_char;

use serde::Serialize;
use velocity_core::{
    discard_file, get_current_branch, get_diff_stats, get_recent_commits, get_status, is_git_repo,
    stage_file, unstage_file,
};

#[derive(Serialize)]
struct FfiResponse<T: Serialize> {
    ok: bool,
    value: Option<T>,
    error: Option<String>,
}

#[no_mangle]
pub extern "C" fn velocity_string_free(value: *mut c_char) {
    if value.is_null() {
        return;
    }
    unsafe {
        let _ = CString::from_raw(value);
    }
}

#[no_mangle]
pub extern "C" fn velocity_git_is_repo(path: *const c_char) -> *mut c_char {
    respond_with_path(path, is_git_repo)
}

#[no_mangle]
pub extern "C" fn velocity_git_current_branch(path: *const c_char) -> *mut c_char {
    respond_with_path(path, get_current_branch)
}

#[no_mangle]
pub extern "C" fn velocity_git_status(path: *const c_char) -> *mut c_char {
    respond_with_path(path, get_status)
}

#[no_mangle]
pub extern "C" fn velocity_git_diff_stats(path: *const c_char) -> *mut c_char {
    respond_with_path(path, get_diff_stats)
}

#[no_mangle]
pub extern "C" fn velocity_git_recent_commits(path: *const c_char, count: i32) -> *mut c_char {
    let count = if count <= 0 { 3 } else { count as usize };
    respond_with_path(path, |path| get_recent_commits(path, count))
}

#[no_mangle]
pub extern "C" fn velocity_git_stage_file(
    repo_path: *const c_char,
    file_path: *const c_char,
) -> *mut c_char {
    respond_with_two_paths(repo_path, file_path, stage_file)
}

#[no_mangle]
pub extern "C" fn velocity_git_unstage_file(
    repo_path: *const c_char,
    file_path: *const c_char,
) -> *mut c_char {
    respond_with_two_paths(repo_path, file_path, unstage_file)
}

#[no_mangle]
pub extern "C" fn velocity_git_discard_file(
    repo_path: *const c_char,
    file_path: *const c_char,
) -> *mut c_char {
    respond_with_two_paths(repo_path, file_path, discard_file)
}

fn respond_with_path<T, F, E>(path: *const c_char, action: F) -> *mut c_char
where
    T: Serialize,
    F: FnOnce(&str) -> Result<T, E>,
    E: ToString,
{
    match read_c_string(path) {
        Ok(path) => respond(action(&path)),
        Err(err) => respond::<T, _>(Err(err)),
    }
}

fn respond_with_two_paths<T, F, E>(
    repo_path: *const c_char,
    file_path: *const c_char,
    action: F,
) -> *mut c_char
where
    T: Serialize,
    F: FnOnce(&str, &str) -> Result<T, E>,
    E: ToString,
{
    let repo_path = match read_c_string(repo_path) {
        Ok(value) => value,
        Err(err) => return respond::<T, _>(Err(err)),
    };
    let file_path = match read_c_string(file_path) {
        Ok(value) => value,
        Err(err) => return respond::<T, _>(Err(err)),
    };
    respond(action(&repo_path, &file_path))
}

fn respond<T, E>(result: Result<T, E>) -> *mut c_char
where
    T: Serialize,
    E: ToString,
{
    let payload = match result {
        Ok(value) => FfiResponse {
            ok: true,
            value: Some(value),
            error: None,
        },
        Err(error) => FfiResponse::<T> {
            ok: false,
            value: None,
            error: Some(error.to_string()),
        },
    };
    let json = serde_json::to_string(&payload).unwrap_or_else(|error| {
        format!(
            r#"{{"ok":false,"value":null,"error":"failed to serialize FFI response: {error}"}}"#
        )
    });
    CString::new(json).unwrap_or_default().into_raw()
}

fn read_c_string(value: *const c_char) -> Result<String, String> {
    if value.is_null() {
        return Err("received null string pointer".to_string());
    }
    let value = unsafe { CStr::from_ptr(value) };
    value
        .to_str()
        .map(|value| value.to_string())
        .map_err(|error| format!("invalid UTF-8 string: {error}"))
}

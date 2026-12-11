//! Refuse automatic proxy changes while another known client owns a core.
use anyhow::{Context as _, Result, bail};
use std::{
    os::windows::io::{AsRawHandle as _, FromRawHandle as _, OwnedHandle},
    sync::atomic::{AtomicBool, Ordering},
};
use windows_sys::Win32::{
    Foundation::{ERROR_NO_MORE_FILES, INVALID_HANDLE_VALUE},
    System::Diagnostics::ToolHelp::{
        CreateToolhelp32Snapshot, PROCESSENTRY32W, Process32FirstW, Process32NextW, TH32CS_SNAPPROCESS,
    },
};

// Fail closed until the initial process inspection has completed.
static PROTECTED: AtomicBool = AtomicBool::new(true);

fn is_other_client(name: &str) -> bool {
    [
        "Clash for Windows.exe",
        "clash-win64.exe",
        "clash-win32.exe",
        "clash-verge.exe",
        "verge-mihomo.exe",
        "verge-mihomo-alpha.exe",
    ]
    .iter()
    .any(|candidate| name.eq_ignore_ascii_case(candidate))
}

fn is_other_instance(name: &str, pid: u32, current_pid: u32) -> bool {
    pid != current_pid && is_other_client(name)
}

pub(crate) fn refresh() -> Result<()> {
    PROTECTED.store(true, Ordering::SeqCst);
    inspect_processes()?;
    PROTECTED.store(false, Ordering::SeqCst);
    Ok(())
}

pub(crate) fn ensure_proxy_safe() -> Result<()> {
    if PROTECTED.load(Ordering::SeqCst) {
        bail!("another proxy client may be running; system proxy was left unchanged");
    }
    Ok(())
}

fn inspect_processes() -> Result<()> {
    let raw = unsafe { CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0) };
    if raw == INVALID_HANDLE_VALUE {
        return Err(std::io::Error::last_os_error()).context("cannot inspect existing proxy clients");
    }
    let snapshot = unsafe { OwnedHandle::from_raw_handle(raw) };
    let mut entry = PROCESSENTRY32W {
        dwSize: std::mem::size_of::<PROCESSENTRY32W>() as u32,
        ..unsafe { std::mem::zeroed() }
    };
    let mut found = unsafe { Process32FirstW(snapshot.as_raw_handle(), &mut entry) };
    while found != 0 {
        let length = entry
            .szExeFile
            .iter()
            .position(|value| *value == 0)
            .unwrap_or(entry.szExeFile.len());
        let name = String::from_utf16_lossy(&entry.szExeFile[..length]);
        if is_other_instance(&name, entry.th32ProcessID, std::process::id()) {
            bail!("proxy client {name} (PID {}) is already running", entry.th32ProcessID);
        }
        found = unsafe { Process32NextW(snapshot.as_raw_handle(), &mut entry) };
    }
    if std::io::Error::last_os_error().raw_os_error() != Some(ERROR_NO_MORE_FILES as i32) {
        return Err(std::io::Error::last_os_error()).context("proxy process enumeration did not complete");
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::{is_other_client, is_other_instance};

    #[test]
    fn recognises_cfw_and_other_verge_cores_without_blocking_our_gui() {
        assert!(is_other_client("CLASH-WIN64.EXE"));
        assert!(is_other_client("Clash for Windows.exe"));
        assert!(is_other_client("verge-mihomo-alpha.exe"));
        assert!(is_other_client("clash-verge.exe"));
        assert!(!is_other_client("explorer.exe"));
        assert!(!is_other_instance("clash-verge.exe", 42, 42));
        assert!(is_other_instance("clash-verge.exe", 43, 42));
    }
}

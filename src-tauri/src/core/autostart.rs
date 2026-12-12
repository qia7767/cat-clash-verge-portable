use crate::{config::Config, core::handle::Handle};
use anyhow::Result;
use clash_verge_logging::{Type, logging};

pub async fn update_launch() -> Result<()> {
    let enable_auto_launch = { Config::verge().await.latest_arc().enable_auto_launch };
    let is_enable = enable_auto_launch.unwrap_or(false);
    logging!(info, Type::System, "Setting auto-launch enabled state to: {is_enable}");

    #[cfg(windows)]
    if crate::utils::dirs::portable_home_dir()?.is_some() {
        return portable::update(is_enable);
    }
    #[cfg(all(target_os = "linux", feature = "portable"))]
    {
        return portable::update(is_enable);
    }

    let app_handle = Handle::app_handle();
    cfg_select! {
        target_os = "windows" => {
            use crate::utils::schtasks;
            use tauri_plugin_clash_verge_sysinfo::is_current_app_handle_admin;

            let is_admin = is_current_app_handle_admin(app_handle);
            schtasks::set_auto_launch(is_enable, is_admin).await?;
        }
        _ => {
            use clash_verge_logging::logging_error;
            use tauri_plugin_autostart::ManagerExt as _;

            let autostart_manager = app_handle.autolaunch();
            if is_enable {
                logging_error!(Type::System, "{:?}", autostart_manager.enable());
            } else {
                logging_error!(Type::System, "{:?}", autostart_manager.disable());
            }
        }
    }

    Ok(())
}

#[cfg(any(windows, all(target_os = "linux", feature = "portable")))]
mod portable {
    use anyhow::{Context, Result, bail};
    use std::path::Path;

    // Stable and installation-specific: one copy cannot remove another copy's entry.
    fn identifier(path: &Path) -> u64 {
        path.to_string_lossy()
            .as_bytes()
            .iter()
            .fold(0xcbf29ce484222325u64, |h, b| {
                (h ^ u64::from(*b)).wrapping_mul(0x100000001b3)
            })
    }

    #[cfg(windows)]
    pub fn update(enable: bool) -> Result<()> {
        use std::os::windows::process::CommandExt;
        let exe = std::env::current_exe()?;
        let name = format!("Cat Clash Portable {:016x}.lnk", identifier(&exe));
        // Windows resolves the real Startup known folder, including redirected profiles.
        // WScript.Shell produces a regular shell shortcut without installing a service.
        let script = r#"
$ErrorActionPreference = 'Stop'
$folder = [Environment]::GetFolderPath('Startup')
if (-not $folder) { throw 'Windows Startup folder is unavailable' }
$path = Join-Path $folder $env:CAT_STARTUP_NAME
$shell = New-Object -ComObject WScript.Shell
if (Test-Path -LiteralPath $path) {
  $existing = $shell.CreateShortcut($path)
  if (-not [String]::Equals($existing.TargetPath, $env:CAT_STARTUP_EXE, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Startup shortcut belongs to a different application'
  }
}
if ($env:CAT_STARTUP_ENABLE -eq '1') {
  $link = $shell.CreateShortcut($path)
  $link.TargetPath = $env:CAT_STARTUP_EXE
  $link.WorkingDirectory = Split-Path -Parent $env:CAT_STARTUP_EXE
  $link.Description = 'Cat Clash portable'
  $link.Save()
} elseif (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path }
"#;
        let output = std::process::Command::new("powershell.exe")
            .args(["-NoProfile", "-NonInteractive", "-Command", script])
            .env("CAT_STARTUP_EXE", &exe)
            .env("CAT_STARTUP_NAME", name)
            .env("CAT_STARTUP_ENABLE", if enable { "1" } else { "0" })
            .creation_flags(0x08000000)
            .output()
            .context("Failed to manage Startup shortcut")?;
        if !output.status.success() {
            bail!(
                "Failed to manage Startup shortcut: {}",
                String::from_utf8_lossy(&output.stderr)
            );
        }
        Ok(())
    }

    #[cfg(all(target_os = "linux", feature = "portable"))]
    pub fn update(enable: bool) -> Result<()> {
        let launcher = std::env::var("CAT_CLASH_LAUNCHER").context("Portable launcher path is unavailable")?;
        let directory =
            std::env::var("CAT_CLASH_AUTOSTART_DIR").context("Desktop autostart directory is unavailable")?;
        update_linux(enable, Path::new(&launcher), Path::new(&directory))
    }

    #[cfg(all(target_os = "linux", feature = "portable"))]
    fn update_linux(enable: bool, launcher: &Path, directory: &Path) -> Result<()> {
        use std::fs;
        if !launcher.is_absolute() || !directory.is_absolute() {
            bail!("Autostart paths must be absolute");
        }
        let raw = launcher.to_str().context("Launcher path is not UTF-8")?;
        if raw.contains(['\n', '\r', '\0']) {
            bail!("Invalid launcher path");
        }
        let escaped = raw
            .replace('\\', "\\\\")
            .replace('"', "\\\"")
            .replace('$', "\\$")
            .replace('`', "\\`")
            .replace('%', "%%");
        let content = format!(
            "[Desktop Entry]\nType=Application\nName=Cat Clash\nExec=\"{escaped}\"\nTerminal=false\nX-GNOME-Autostart-enabled=true\n"
        );
        let entry = directory.join(format!("cat-clash-portable-{:016x}.desktop", identifier(launcher)));
        if entry.exists() && fs::read_to_string(&entry).context("Cannot inspect existing autostart entry")? != content {
            bail!("Autostart entry already exists and is not owned by this installation");
        }
        if enable {
            fs::create_dir_all(directory)?;
            fs::write(entry, content)?;
        } else if entry.exists() {
            fs::remove_file(entry)?;
        }
        Ok(())
    }
}

use std::{
    env,
    error::Error,
    path::Path,
    process::Command,
    thread::sleep,
    time::{Duration, Instant},
};
use windows::{
    Win32::{
        Foundation::{HWND, LPARAM, WPARAM},
        System::Com::*,
        UI::{
            Shell::{IShellLinkW, ShellLink},
            WindowsAndMessaging::*,
        },
    },
    core::{HSTRING, Interface},
};
type Result = std::result::Result<(), Box<dyn Error>>;

struct Search {
    pid: u32,
    found: Option<HWND>,
}
unsafe extern "system" fn visit(hwnd: HWND, data: LPARAM) -> windows::core::BOOL {
    unsafe {
        let s = &mut *(data.0 as *mut Search);
        let mut pid = 0;
        GetWindowThreadProcessId(hwnd, Some(&mut pid));
        if pid == s.pid && GetWindowTextLengthW(hwnd) > 0 {
            s.found = Some(hwnd);
            return false.into();
        }
    }
    true.into()
}

fn probe(bin: &Path, dir: &Path) -> Result {
    let mut child = Command::new(bin)
        .arg("--cwd")
        .arg(dir)
        .env("INALTERM_CONFIG_DIR", dir)
        .env("INALTERM_NO_HOST", "1")
        .spawn()?;
    let result = (|| -> Result {
        let start = Instant::now();
        let mut s = Search {
            pid: child.id(),
            found: None,
        };
        let hwnd = loop {
            if child.try_wait()?.is_some() {
                return Err("Inalterm exited before opening".into());
            }
            unsafe {
                let _ = EnumWindows(Some(visit), LPARAM((&mut s as *mut Search) as isize));
            }
            if let Some(h) = s.found {
                break h;
            }
            if start.elapsed() > Duration::from_secs(50) {
                return Err("Window timeout".into());
            }
            sleep(Duration::from_millis(100));
        };
        sleep(Duration::from_secs(2));
        unsafe {
            let mut pid = 0;
            GetWindowThreadProcessId(hwnd, Some(&mut pid));
            if pid != s.pid
                || child.try_wait()?.is_some()
                || SendMessageTimeoutW(
                    hwnd,
                    WM_NULL,
                    WPARAM(0),
                    LPARAM(0),
                    SMTO_ABORTIFHUNG,
                    3000,
                    None,
                )
                .0 == 0
            {
                return Err("Window unresponsive".into());
            }
            PostMessageW(Some(hwnd), WM_CLOSE, WPARAM(0), LPARAM(0))?;
        }
        let start = Instant::now();
        while child.try_wait()?.is_none() {
            if start.elapsed() > Duration::from_secs(30) {
                return Err("Close timeout".into());
            }
            sleep(Duration::from_millis(80));
        }
        Ok(())
    })();
    if result.is_err() {
        let _ = child.kill();
        let _ = child.wait();
    }
    result
}

fn pin(bin: &Path, path: &Path) -> Result {
    unsafe {
        CoInitializeEx(None, COINIT_APARTMENTTHREADED).ok()?;
        let link: IShellLinkW = CoCreateInstance(&ShellLink, None, CLSCTX_INPROC_SERVER)?;
        let file: IPersistFile = link.cast()?;
        let name = HSTRING::from(path.as_os_str());
        file.Load(&name, STGM_READ)?;
        let mut dest = [0u16; 32768];
        link.GetPath(&mut dest, std::ptr::null_mut(), 0)?;
        let len = dest.iter().position(|v| *v == 0).unwrap_or(dest.len());
        if !String::from_utf16_lossy(&dest[..len]).eq_ignore_ascii_case(&bin.to_string_lossy()) {
            link.SetPath(&HSTRING::from(bin.as_os_str()))?;
            file.Save(&name, true)?;
        }
    }
    Ok(())
}

fn main() -> Result {
    let a: Vec<_> = env::args_os().collect();
    if a.len() != 4 {
        return Err("Expected probe|pin, executable and path".into());
    }
    let bin = Path::new(&a[2]);
    let path = Path::new(&a[3]);
    match a[1].to_str() {
        Some("probe") => probe(bin, path),
        Some("pin") => pin(bin, path),
        _ => Err("Unknown operation".into()),
    }
}

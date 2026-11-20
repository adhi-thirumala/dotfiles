//! helium-open: kitty --single-instance style launcher for Helium.
//! Speaks Chromium's ProcessSingleton protocol directly on the profile's
//! SingletonSocket, so the running browser opens a new window without
//! loading the ~250 MB helium binary first. Falls back to the normal
//! wrapper when no browser is running (or the socket is stale).
//!
//! Build: rustc -C opt-level=3 -C strip=symbols -o ~/.local/bin/helium-open ~/.config/scripts/helium-open.rs

use std::env;
use std::io::{Read, Write};
use std::net::Shutdown;
use std::os::unix::ffi::OsStrExt;
use std::os::unix::net::UnixStream;
use std::os::unix::process::CommandExt;
use std::path::PathBuf;
use std::process::{Command, ExitCode};
use std::time::Duration;

const FALLBACK: &str = "/usr/bin/helium-browser";

fn socket_path() -> Option<PathBuf> {
    let cfg = env::var_os("XDG_CONFIG_HOME")
        .filter(|v| !v.is_empty())
        .map(PathBuf::from)
        .or_else(|| env::var_os("HOME").map(|h| PathBuf::from(h).join(".config")))?;
    Some(cfg.join("net.imput.helium/SingletonSocket"))
}

/// Ok(()) iff the running browser ACKed the request.
fn send(args: &[std::ffi::OsString]) -> std::io::Result<()> {
    let path = socket_path().ok_or(std::io::ErrorKind::NotFound)?;
    let mut sock = UnixStream::connect(path)?;
    // Message: "START\0<cwd>\0<argv0>\0<argv1>..." then half-close; server replies "ACK".
    let mut msg = b"START\0".to_vec();
    msg.extend_from_slice(env::current_dir()?.as_os_str().as_bytes());
    msg.extend_from_slice(b"\0helium");
    for a in args {
        msg.push(0);
        msg.extend_from_slice(a.as_bytes());
    }
    sock.write_all(&msg)?;
    sock.shutdown(Shutdown::Write)?;
    sock.set_read_timeout(Some(Duration::from_secs(5)))?;
    let mut ack = [0u8; 8];
    let n = sock.read(&mut ack)?;
    if ack[..n].starts_with(b"ACK") {
        Ok(())
    } else {
        Err(std::io::ErrorKind::InvalidData.into())
    }
}

fn main() -> ExitCode {
    let args: Vec<_> = env::args_os().skip(1).collect();
    if send(&args).is_ok() {
        return ExitCode::SUCCESS;
    }
    let err = Command::new(FALLBACK).args(&args).exec();
    eprintln!("helium-open: exec {FALLBACK}: {err}");
    ExitCode::from(127)
}

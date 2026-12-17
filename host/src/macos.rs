//! ScreenCaptureKit and AppKit bridge. See macos.m for ownership of the stream and samples.
use std::ffi::c_void;
use std::ptr::NonNull;
use std::sync::{mpsc, Arc, Mutex};

use crate::modes::music::Bands;
use crate::modes::screen::Capture;

unsafe extern "C" {
    fn CGMainDisplayID() -> u32;
    fn CGGetActiveDisplayList(max: u32, ids: *mut u32, count: *mut u32) -> i32;
    fn CGDisplayPixelsWide(id: u32) -> usize;
    fn CGDisplayPixelsHigh(id: u32) -> usize;
    fn dl_permission() -> bool;
    fn dl_open(id: u32, width: u32, height: u32) -> *mut c_void;
    fn dl_read(handle: *mut c_void, dest: *mut c_void, capacity: usize, audio: bool) -> isize;
    fn dl_close(handle: *mut c_void);
    fn dl_output_device() -> u32;
    fn dl_show_window();
    fn dl_configure_status_item(item: *const c_void);
}

pub(crate) fn configure_status_item(tray: &tray_icon::TrayIcon) {
    if let Some(item) = tray.ns_status_item() {
        // Called from tray construction on the main thread. The tray owns the NSStatusItem.
        unsafe { dl_configure_status_item(std::ptr::from_ref(&*item).cast()) }
    }
}

pub(crate) fn show_window() {
    unsafe { dl_show_window() }
}

pub fn audio_output() -> Result<String, String> {
    match unsafe { dl_output_device() } {
        0 => Err("no default output device".into()),
        id => Ok(format!("Core Audio output device {id}")),
    }
}

fn permission() -> Result<(), String> {
    if unsafe { dl_permission() } {
        Ok(())
    } else {
        Err("Bitte unter „Datenschutz & Sicherheit“ die Bildschirm- und Systemaudioaufnahme erlauben und duckylight neu starten.".into())
    }
}

struct Stream(NonNull<c_void>);

// DLStream is retained until Drop, synchronizes its sample storage and has no thread affinity.
unsafe impl Send for Stream {}

impl Drop for Stream {
    fn drop(&mut self) {
        unsafe { dl_close(self.0.as_ptr()) }
    }
}

impl Stream {
    fn start(id: u32, width: u32, height: u32) -> Result<Self, String> {
        NonNull::new(unsafe { dl_open(id, width, height) })
            .map(Self)
            .ok_or_else(|| "Die Aufnahme ließ sich nicht starten.".into())
    }

    fn read(&mut self, data: &mut [u8], audio: bool) -> Result<usize, String> {
        // dl_read copies at most capacity bytes and never retains the destination.
        let n = unsafe { dl_read(self.0.as_ptr(), data.as_mut_ptr().cast(), data.len(), audio) };
        usize::try_from(n).map_err(|_| "macOS hat die Aufnahme beendet. Bitte die Aufnahmeberechtigung prüfen.".into())
    }
}

struct Screen {
    active: Option<(u32, u32, u32, Stream)>,
}

pub(crate) fn open() -> Result<Box<dyn Capture>, String> {
    permission()?;
    Ok(Box::new(Screen { active: None }))
}

fn displays() -> Vec<u32> {
    let mut ids = [0; 32];
    let mut count = 0;
    // Core Graphics lists the main display first.
    if unsafe { CGGetActiveDisplayList(ids.len() as u32, ids.as_mut_ptr(), &mut count) } != 0 {
        return Vec::new();
    }
    ids[..count as usize].to_vec()
}

fn name(id: u32) -> String {
    format!("Bildschirm {id}")
}

impl Capture for Screen {
    fn monitors(&mut self) -> Vec<String> {
        displays().into_iter().map(name).collect()
    }

    fn grab(&mut self, monitor: Option<&str>, max_width: u32) -> Result<(Vec<u8>, u32, u32), String> {
        let id = match monitor {
            Some(m) => displays()
                .into_iter()
                .find(|&id| name(id) == m)
                .ok_or("Bildschirm getrennt")?,
            None => unsafe { CGMainDisplayID() },
        };
        let (w, h) = unsafe { (CGDisplayPixelsWide(id), CGDisplayPixelsHigh(id)) };
        if w == 0 || h == 0 {
            self.active = None;
            return Err("Kein aktiver Bildschirm".into());
        }
        let width = max_width.clamp(2, 4096) & !1;
        let height = ((width as f64 * h as f64 / w as f64).round() as u32).clamp(2, 4096) & !1;
        if !matches!(self.active, Some((i, x, y, _)) if (i, x, y) == (id, width, height)) {
            self.active = Some((id, width, height, Stream::start(id, width, height)?));
        }
        let mut data = vec![0; (width * height * 4) as usize];
        let result = self.active.as_mut().unwrap().3.read(&mut data, false);
        if result.as_ref().ok() != Some(&data.len()) {
            self.active = None;
            return Err(result
                .err()
                .unwrap_or_else(|| "Kein vollständiges Bildschirmbild empfangen.".into()));
        }
        for pixel in data.chunks_exact_mut(4) {
            pixel.swap(0, 2);
            pixel[3] = 255;
        }
        Ok((data, width, height))
    }
}

// Dropping the sender tells the worker to close the stream, even during silence.
pub(crate) struct Loopback {
    _stop: mpsc::Sender<()>,
}

pub(crate) fn open_audio(bands: Arc<Mutex<Bands>>, error: Arc<Mutex<Option<String>>>) -> Result<Loopback, String> {
    permission()?;
    let mut stream = Stream::start(unsafe { CGMainDisplayID() }, 0, 0)?;
    let (tx, rx) = mpsc::channel();
    std::thread::Builder::new()
        .name("audio".into())
        .spawn(move || {
            let mut bytes = [0; 48000];
            while matches!(rx.try_recv(), Err(mpsc::TryRecvError::Empty)) {
                match stream.read(&mut bytes, true) {
                    Ok(0) => continue,
                    Ok(n) => {
                        let samples: Vec<_> = bytes[..n]
                            .chunks_exact(4)
                            .map(|s| f32::from_ne_bytes(s.try_into().unwrap()))
                            .collect();
                        bands.lock().unwrap().feed(&samples, 48000);
                    }
                    Err(e) => {
                        *error.lock().unwrap() = Some(e);
                        break;
                    }
                }
            }
        })
        .map_err(|e| e.to_string())?;
    Ok(Loopback { _stop: tx })
}

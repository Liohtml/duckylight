//! Writes the program's icon as .ico (Windows), .png (Linux) and .icns (macOS) into packaging/.
//!   cargo run --no-default-features --example make_icon
use duckylight::ui::icon::icon_rgba;
use image::codecs::ico::{IcoEncoder, IcoFrame};
use image::{ExtendedColorType, ImageEncoder, RgbaImage};

// Modern ICNS entries are PNGs prefixed by a four-byte type and a big-endian length.
fn macos_icon() -> Vec<u8> {
    let mut out = b"icns\0\0\0\0".to_vec();
    for (kind, size) in [(b"icp4", 16), (b"icp5", 32), (b"icp6", 64), (b"ic07", 128),
                         (b"ic08", 256), (b"ic09", 512), (b"ic10", 1024)] {
        let mut png = Vec::new();
        image::codecs::png::PngEncoder::new(&mut png)
            .write_image(&icon_rgba(size), size, size, ExtendedColorType::Rgba8).expect("icon frame");
        out.extend(kind);
        out.extend((png.len() as u32 + 8).to_be_bytes());
        out.extend(png);
    }
    let size = out.len() as u32;
    out[4..8].copy_from_slice(&size.to_be_bytes());
    out
}

fn main() {
    let frames: Vec<IcoFrame> = [16u32, 24, 32, 48, 64, 256]
        .iter()
        .map(|s| IcoFrame::as_png(&icon_rgba(*s), *s, *s, ExtendedColorType::Rgba8).expect("icon frame"))
        .collect();
    let ico = std::fs::File::create("packaging/windows/duckylight.ico").expect("create .ico");
    IcoEncoder::new(ico).encode_images(&frames).expect("write .ico");
    RgbaImage::from_raw(256, 256, icon_rgba(256)).expect("icon").save("packaging/linux/duckylight.png").expect("write .png");
    std::fs::write("packaging/macos/duckylight.icns", macos_icon()).expect("write .icns");
    println!("icons written");
}

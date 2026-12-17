# Fedora IoT Kiwix Offline Hotspot (Raspberry Pi 3B / 3B+ / 4 / 5)

A plug-and-play, immutable **Fedora IoT** image for **Raspberry Pi 3B, 3B+, 4, and 5** that turns your Pi into an isolated, self-updating offline knowledge server powered by **Kiwix**, **Podman**, and **Caddy**.

## Supported Hardware & Download

Download **`kiwix-rpi-aarch64.raw.xz`** from the **[Releases](../../releases)** tab—one unified 64-bit (`aarch64`) image supports all four Raspberry Pi models:

| Raspberry Pi Model | Boot Media | Notes |
| :--- | :--- | :--- |
| **Raspberry Pi 3B / 3B+** | microSD card | Uses 2.4GHz Wi-Fi AP; tuned for 1GB RAM (`--threads=2`) |
| **Raspberry Pi 4** | microSD card | Faster USB 3.0 storage throughput for large ZIMs |
| **Raspberry Pi 5** | microSD card | Flash OS to the **microSD slot** and store ZIMs on USB |

## Features
* **Dual-Interface Access:**
  * **Open Wi-Fi Hotspot (`Kiwix-Offline`):** Automatically triggers a captive portal landing directly on **`http://kiwix.lan`**.
  * **Home/Office LAN (`eth0`):** Accessible on your local network at **`http://kiwix.local`** (via Avahi mDNS) on port 80.
* **Strict Wi-Fi Isolation:** Firewall forwarding on the Wi-Fi hotspot (`nm-shared`) is disabled—guests on the open Wi-Fi can only reach Kiwix and cannot access SSH or your home internet when Ethernet is plugged in.
* **Automated ZIM Updates & Hot-Reloading:** A weekly `systemd` timer downloads the latest `.zim` archives whenever Ethernet is connected, deletes outdated versions first to save space, and updates `library.xml` so `kiwix-serve` reloads automatically with permanent dateless URLs (`--nodatealiases`).
* **External USB Storage:** Automatically mounts an `ext4` USB drive labeled `KIWIX-DATA` at `/var/lib/kiwix/zim` (with `nofail` fallback if unplugged).

---

## Quick Start

### 1. Prepare Your USB Storage Drive
Format a USB flash drive or SSD (32GB+ for the starter pack; 256GB+ if enabling full Wikipedia with images) as `ext4` with the label **`KIWIX-DATA`**:
```bash
sudo mkfs.ext4 -L KIWIX-DATA /dev/sdY1
```

### 2. Flash the Image to a microSD Card
Download **`kiwix-rpi-aarch64.raw.xz`** from the **[Releases](../../releases)** tab and write it to your microSD card using **Fedora Media Writer**, **Raspberry Pi Imager**, or `dd`:
```bash
xzcat kiwix-rpi-aarch64.raw.xz | sudo dd of=/dev/sdX bs=4M status=progress conv=fsync
```

### 3. First Boot & Initial ZIM Download
1. Plug the `KIWIX-DATA` USB drive and an Ethernet cable (`eth0`) into your Raspberry Pi, insert the microSD card, and power it on.
2. Wait ~2–3 minutes for first-boot provisioning (`dnsmasq`/`avahi` layering and container image pulls), then connect via SSH:
   ```bash
   ssh kiwix@kiwix.local
   ```
   * **Default username:** `kiwix`
   * **Default password:** `kiwix` *(you will be prompted to set a new password immediately on first login)*
3. Start the initial ZIM download:
   ```bash
   sudo systemctl start kiwix-zim-update.service
   journalctl -u kiwix-zim-update.service -f
   ```

---

## Customizing Your ZIM Library
By default, the image ships with a ~15GB starter pack (`wikipedia_en_all_mini`, `WikiMed`, `Wikivoyage`, `iFixit`, and `wikiHow`).

To add archives—or upgrade to the full ~110GB illustrated English Wikipedia (`wikipedia_en_all_maxi_`) on a 256GB+ USB drive—edit `/etc/kiwix-portal/zim-sources.txt` on the Pi (or `files/zim-sources.txt` in your fork before building) using `<mirror-directory>|<filename-prefix>` entries from [download.kiwix.org/zim](https://kiwix.org), then trigger an update:
```bash
sudo systemctl start kiwix-zim-update.service
```

---

## Forking & Building Your Own Image
1. Fork this repository.
2. *(Optional)* Customize `files/zim-sources.txt`, `files/Caddyfile`, or `kiwix.bu` (such as changing the `Kiwix-Offline` SSID or adding a Wi-Fi password).
3. Push to `main` (or run **Actions → Build Public Fedora IoT Kiwix Image → Run workflow**) to automatically build and publish a fresh `kiwix-rpi-aarch64.raw.xz` release.

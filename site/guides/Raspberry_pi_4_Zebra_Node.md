<a href="https://github.com/zechub/zechub/edit/main/site/guides/Raspberry_pi_4_Zebra_Node.md" target="_blank">
  <img src="https://img.shields.io/badge/Edit-blue" alt="Edit Page"/>
</a>

# Raspberry Pi 4 Guide for Running Zebra

<img src="/content-images/image-2023-11-28-172907488-e7e9fd4ac5.webp" alt="raspberry pi" width="300" height="300"/>

Running the Zebra node software on a Raspberry Pi 4 allows you to participate in the Zcash network as an independent, consensus-compatible node. This guide will walk you through the steps to set up and run Zebra on your Raspberry Pi 4.

## Prerequisites

1. Raspberry Pi 4 with 4 GB of RAM or more. Zebra's [minimum requirements](https://zebra.zfnd.org/user/requirements.html) are 2 CPU cores and 4 GB of RAM; 8 GB gives it more headroom.

2. The 64-bit version of Raspberry Pi OS (Bookworm or later). Zebra's ARM release binaries are built for 64-bit ARM (`aarch64`) and need glibc 2.34 or newer, so they will not run on the 32-bit OS.

3. At least 300 GB of free storage for the Mainnet chain state, and more over time. A 16 GB microSD card is enough for the operating system but not for the chain, so use an external SSD on a USB 3 port.

4. Stable internet connection. The first sync downloads about 300 GB.

5. Keyboard, mouse, and a monitor (for initial setup).

6. SSH client (optional, for remote access).

## Installation

1. __Update Your System__
   Open a terminal or SSH into your Raspberry Pi and ensure your system is up to date by running:

   ```bash
   sudo apt update
   sudo apt upgrade
   ```

2. __Download Zebra__
   Zebra publishes a ready-made `aarch64` Linux binary with each release on [GitHub](https://github.com/ZcashFoundation/zebra/releases/latest). Set `VERSION` to the latest release number (7.3.0 when this page was updated), then download the archive and its checksum file, check the archive, and install `zebrad`:

   ```bash
   VERSION=7.3.0
   wget https://github.com/ZcashFoundation/zebra/releases/download/v$VERSION/zebrad-$VERSION-aarch64-unknown-linux-gnu.tar.gz
   wget https://github.com/ZcashFoundation/zebra/releases/download/v$VERSION/SHA256SUMS
   sha256sum --ignore-missing -c SHA256SUMS
   tar xzf zebrad-$VERSION-aarch64-unknown-linux-gnu.tar.gz zebrad
   sudo install -m 755 zebrad /usr/local/bin/zebrad
   zebrad --version
   ```

   `sha256sum` must print `OK` for the archive. To also check the Cosign signature and the build attestation, follow [Verify and extract an archive](https://zebra.zfnd.org/user/install.html#verify-and-extract-an-archive) in the Zebra book.

   To build from source instead, install the build tools and Rust from [rustup.rs](https://rustup.rs/), because the `rustc` package in Raspberry Pi OS is older than the Rust version Zebra needs:

   ```bash
   sudo apt install build-essential clang libclang-dev git
   curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
   git clone https://github.com/ZcashFoundation/zebra.git
   cd zebra
   cargo build --release --bin zebrad
   ```

   The binary is then at `target/release/zebrad`. Ensure that your Raspberry Pi is adequately cooled, as compiling can generate heat.

3. __Configuration__
   Zebra reads a TOML file named `zebrad.toml`, not a `zcash.conf`. Generate one with Zebra's default settings at the location Zebra reads by default:

   ```bash
   mkdir -p ~/.config
   zebrad generate -o ~/.config/zebrad.toml
   ```

   Then edit `~/.config/zebrad.toml`:

   - Under `[state]`, set `cache_dir` to a folder on your SSD, for example `cache_dir = "/mnt/ssd/zebra"`. By default Zebra stores the chain in `~/.cache/zebra` on the microSD card.
   - Under `[health]`, add `listen_addr = "127.0.0.1:8080"` to turn on the status endpoints used in step 5.

4. __Start Zebra__
   Start the node:

   ```bash
   zebrad start
   ```

   Zebra loads `~/.config/zebrad.toml` automatically. For a config file stored elsewhere, use `zebrad -c /path/to/zebrad.toml start`. The node connects to peers on port 8233 and begins syncing the Zcash blockchain. A first sync from genesis takes days on Mainnet; to start from a recent height, see [Syncing from a State Snapshot](https://zebra.zfnd.org/user/snapshots.html).

5. __Monitoring__
   Zebra prints its sync progress, such as the latest verified block height, in the terminal. Port 8233 is the peer-to-peer port and does not serve web pages. With the `[health]` setting from step 3, you can check the node from another terminal:

   ```bash
   curl http://127.0.0.1:8080/healthy
   curl http://127.0.0.1:8080/ready
   ```

   `/healthy` answers `ok` once Zebra has live peers. `/ready` answers `syncing` with HTTP status 503 until the node is near the chain tip, then returns HTTP status 200. See [Zebra Health Endpoints](https://zebra.zfnd.org/user/health.html) for the thresholds.

<img src="/content-images/image-2023-11-28-173024853-99540511cf.webp" alt="zebra logo" width="200" height="200"/>

## Troubleshooting

If you encounter any issues with building or running Zebra, check the [Zebra documentation](https://zebra.zfnd.org/user/troubleshooting.html) for troubleshooting tips and additional information.

Make sure to keep your Raspberry Pi cool, as running a node can generate heat. You might want to use a cooling solution, such as a fan or a heat sink.

## Conclusion

By following this guide, you should have successfully set up and run Zebra on your Raspberry Pi 4. You're now contributing to the Zcash network as an independent node, helping to secure the privacy of Zcash transactions.

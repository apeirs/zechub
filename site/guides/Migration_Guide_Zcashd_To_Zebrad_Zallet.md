# Migration Guide: From zcashd to Zebrad/Zallet

The traditional zcashd full node, maintained by *Electric Coin Company (ECC)* / *Zodl*, has been replaced by Zebra and Zallet. zcashd reached its end-of-support halt on 18 July 2026 and no longer runs.

- Zebra is a modern Rust implementation of the Zcash protocol developed by the Zcash Foundation
- Zallet is a lightweight wallet built to interface seamlessly with Zebra nodes developed by Zodl

<div className="my-8 w-full max-w-3xl mx-auto rounded-2xl overflow-hidden shadow-xl">
![Diagram: zcashd splitting into zebrad for node duties and Zallet for wallet duties](/content-images/SJNBsSYTel-dfd19f34e4.webp)
</div>

This guide walks you through the migration from **zcashd** to **Zebrad** and **Zallet**, including setup, wallet import, and troubleshooting common migration issues.

---

## zcashd stopped running on 18 July 2026

**What this means**

- zcashd reached its end-of-support halt on 18 July 2026. It will not sync to the chain tip again, and it cannot send or receive funds. This is finished, not planned.
- zcashd's two jobs are now split: **zebrad** is the full node, and **Zallet** is the wallet.
- Zallet is in **beta**. Breaking changes can occur between releases, and some zcashd JSON-RPC methods are not implemented yet. Check the [method status matrix](https://zcash.github.io/zallet/zcashd/rpc_status.html) before you depend on a specific call.
- If you still hold **Sprout** funds, read the warning in step 6 first. Zallet does not support the Sprout pool, and the usual way to move those funds required a running zcashd.

**Why Migrate - Beyond Deprecation**

Even leaving deprecation aside, there are compelling reasons to move:
- Security & Robustness: Rust's memory-safety and modern tooling reduce risks of vulnerabilities.
- Performance & Efficiency: Zebrad is designed for parallelism, more efficient resource usage, and faster sync.
- Modular Architecture: Separating node logic (Zebrad) from wallet UI (Zallet) offers clearer boundaries and better upgrade paths.
- Future Ecosystem Compatibility: Tools, enhancements, and the rest of Zcash's ecosystem will increasingly target Zebrad/Zallet.
- Peace of Mind: Avoid being stuck running a deprecated, unsupported component.

### Now let's dive into the Migration guide

**1. Backup Everything**
* Backup your wallet.dat (or any other wallet file / key store) from your zcashd node.

<div className="my-8 w-full max-w-3xl mx-auto rounded-2xl overflow-hidden shadow-xl">
![bash (1)](/content-images/SJ_0mUtTxg-1441185a72.svg)
</div>

* Save your zcash.conf and any custom settings.
* Export a copy of any RPC scripts or automation you use.
* Verify that your backups are valid (e.g. in another environment, try to open or inspect them).
* Review which JSON-RPC methods you're currently relying on.
* Compare against the planned compatibility table maintained on the [Zcash support site](https://z.cash/support/zcashd-deprecation/) 
* Prepare for changes or missing methods (some might need workaround or adaptation).

**2. System Requirements & Disk Space**
* Disk space is the requirement people underestimate. The Zcash chain passed **270 GB** in August 2026, so allow at least **300 GB** of free space, on an SSD if you can.
* Ensure your machine has stable network, CPU, RAM.
* An internet connection 
* Rust & Cargo, because step 3 compiles zebrad from source. Building Zallet from source as well needs Rust 1.95 or later.
* Zallet and zebrad on the same machine. Zallet opens zebrad's state directory directly (read-only), so it cannot use a node on another host.

**3. Install / Setup Zebrad**

Zallet reads chain data straight from zebrad's state database through Zebra's indexer interface, which only exists in a `zebrad` built with the `indexer` feature ([Zallet Book: Reading chain state from a local zebrad](https://zcash.github.io/zallet/guide/setup.html#reading-chain-state-from-a-local-zebrad)). The pre-built Zebra binaries and Docker images are built with Zebra's default release features only, so they give you a working node that Zallet cannot use. For this migration, build zebrad with the feature:

```bash
# Build dependencies from Zebra's README ("Manual Install"); Debian/Ubuntu package names shown
sudo apt install -y clang libclang-dev protobuf-compiler
cargo install --locked zebrad --features indexer
```

This builds the latest zebrad release from crates.io and puts it in `~/.cargo/bin`. See [Building and Installing Zebra](https://zebra.zfnd.org/user/install.html) for other systems.

**4. Configuration & Launch**  
Generate a default config:

```bash
zebrad generate -o ~/.config/zebrad.toml
```

zebrad looks for its config at `~/.config/zebrad.toml` by default. Edit it to your preferences (listen address, ports, state directory, caching). Zallet needs two settings in the existing `[rpc]` section, because the JSON-RPC port is off by default and the indexer port has no default:

```toml
[rpc]
listen_addr = "127.0.0.1:8232"
indexer_listen_addr = "127.0.0.1:8230"
```

Leave `enable_cookie_auth = true`: zebrad then writes an RPC cookie to `~/.cache/zebra/.cookie`, which Zallet uses in step 6. Zebra's state lives in the `[state]` section's `cache_dir`, `~/.cache/zebra` by default.

**Start the node:**

<div className="my-8 w-full max-w-3xl mx-auto rounded-2xl overflow-hidden shadow-xl">
![image](/content-images/H1KPkvt6gl-864c48ca40.webp)
</div>

Its startup log lists the compiled features; `indexer` should be among them.

The node will begin syncing from genesis - expect several hours (or more) depending on hardware and network. Let it reach the chain tip before you import your wallet in step 6.

**5. Install / Setup Zallet (Wallet)**

Zallet is designed to replace the wallet portion of zcashd. It is a command-line wallet with a JSON-RPC interface; there is no GUI.

Zallet is two binaries: `zallet`, a launcher, and `zallet-zebra`, the backend it runs. The signed release archives on the [Zallet release page](https://github.com/zcash/zallet/releases) contain both, built with the migration commands used in step 6.

**Or build from source** (Rust 1.95 or later):

```bash
sudo apt install -y clang libclang-dev protobuf-compiler
cargo install --locked --git https://github.com/zcash/zallet.git zallet-zebra --features rpc-cli,zcashd-import
cargo install --locked --git https://github.com/zcash/zallet.git zallet
```

Install both. The `zcashd-import` feature provides the migration commands and is off by default in a source build ([Zallet Book: Installation](https://zcash.github.io/zallet/guide/installation/index.html)). You connect Zallet to zebrad in its config file, in step 6.

**6. Importing Your zcashd Wallet into Zallet**

You do not need a running zcashd for this. Zallet reads the `wallet.dat` file directly, which matters because zcashd can no longer be started.

You do need zebrad from step 4 running and synced to the chain tip. The wallet import looks up your transactions on the chain through it to set each account's birthday, and an unsynced node can produce a birthday later than your wallet's history, so the scan then never finds the earlier funds ([Zallet Book: Migrating from zcashd](https://zcash.github.io/zallet/zcashd/index.html), step 1).

> **Keep `wallet.dat`.** The migration reports anything it cannot represent in a Zallet wallet instead of importing it, and that key material then exists only in `wallet.dat`. Do not delete it after migrating.

First convert your config:

```bash
# translate zcash.conf into zallet.toml
zallet -d /path/to/zallet/datadir migrate-zcash-conf --zcashd-datadir /path/to/zcashd/datadir \
  -o /path/to/zallet/datadir/zallet.toml \
  --this-is-beta-code-and-you-will-need-to-redo-the-migration-later
```

The generated `zallet.toml` has an empty `[indexer]` section. Fill it in and add the `[indexer.read_state_service]` section, so Zallet can reach zebrad. Also check `[rpc]`: Zallet's JSON-RPC server stays off unless it has a `bind` address. A `rpcbind` line in `zcash.conf` carries over (on port 8234), `rpcport` does not, so add one if the section is empty:

```toml
[indexer]
validator_address = "127.0.0.1:8232"                      # zebrad's [rpc] listen_addr
validator_cookie_path = "/home/<username>/.cache/zebra/.cookie"

[indexer.read_state_service]
grpc_address = "127.0.0.1:8230"                           # zebrad's [rpc] indexer_listen_addr
zebra_state_path = "/home/<username>/.cache/zebra"        # zebrad's [state] cache_dir

[rpc]
bind = ["127.0.0.1:28232"]                                # keep this on a loopback address
```

If `migrate-zcash-conf` stops with "To allow a migration with warnings, use '--allow-warnings'", read the warnings above that line (an `rpcport` setting is one cause), then run it again with `--allow-warnings` added. If you set `rpc_user`/`rpc_password` in zebrad instead of using its cookie, use `validator_user` and `validator_password` here. Without the `[indexer.read_state_service]` section, the wallet import and `zallet start` stop with "the zebra-state backend requires an [indexer.read_state_service] config section".

Then set up wallet encryption and import your wallet:

```bash
# create the age identity that encrypts your keys (add -p to protect it with a passphrase)
zallet -d /path/to/zallet/datadir generate-encryption-identity
zallet -d /path/to/zallet/datadir init-wallet-encryption

# import wallet.dat into Zallet's wallet.db
zallet -d /path/to/zallet/datadir migrate-zcashd-wallet --zcashd-datadir /path/to/zcashd/datadir \
  --this-is-beta-code-and-you-will-need-to-redo-the-migration-later
```

The order matters: `init-wallet-encryption` needs the identity file and stops with "Encryption identity file could not be located" without it, and the identity has to exist before any keys are imported. Pass the same `-d` to every command; without it Zallet uses `~/.zallet` instead of the datadir you wrote the config to. During the beta, both migration commands refuse to run without the `--this-is-beta-code-and-you-will-need-to-redo-the-migration-later` flag.

The migration commands are in the release archives, and in source builds with the `zcashd-import` feature (step 5). Reading `wallet.dat` needs the `db_dump` utility from Berkeley DB 6.2, the version zcashd used; Zallet ships its own copy, so you don't need zcashd or Berkeley DB installed. If you have more than one wallet file, run the command once per file and add `--allow-multiple-wallet-imports` on the later runs; each becomes its own set of accounts. Your `rpcuser` and `rpcpassword` are not carried over, because Zallet's JSON-RPC uses cookie authentication by default; add credentials with `zallet add-rpc-user` if you need them.

**Decide before the first run whether to pass `--allow-partial-import`.** Without it, the import fails if any account or transparent spending key cannot be imported, but only after it has written the accounts it could import, and a second run against the same wallet database is then refused. Do not get past that with `--allow-multiple-wallet-imports`, which is for a different `wallet.dat`. Start over instead: delete `wallet.db`, run `init-wallet-encryption` again (the identity file can stay), and migrate again with `--allow-partial-import`.

**What comes across**

* Mnemonic seeds and the keys derived from them, with accounts rebuilt to match the zcashd wallet
* Standalone imported Sapling spending keys and transparent keys
* Transparent watch-only entries that include their public key or redeem script
* Account birthdays, so chain scanning starts at the right height

**What does not come across.** These are reported with counts rather than imported:

* **Sprout spending keys and funds.** Zallet does not support the Sprout pool. The documented route was to move Sprout funds out using zcashd before retiring it, and that is no longer possible. If this affects you, ask on the [Zcash R&D Discord](https://discord.gg/xpzPR53xtU) or the [community forum](https://forum.zcashcommunity.com/) before doing anything else.
* Address book entries
* Watch-only entries stored without a public key or redeem script, and entries with uncompressed public keys
* Regtest wallets

**Backing up afterwards.** A mnemonic on its own is not a complete backup, because imported keys exist only in the wallet database. Keep secure copies of `wallet.db`, the age encryption identity file named by the `keystore.encryption_identity` option, and your mnemonic phrase, and keep the original `wallet.dat`. Note that `wallet.db` is not itself encrypted: it holds your transaction history and viewing keys in the clear, so store the backup somewhere safe.

**Confirm your mnemonic backup.** A migrated mnemonic starts out unconfirmed, and until you confirm it Zallet will not create new accounts or addresses from it (`z_getnewaccount` and `z_getaddressforaccount` return error -18). The import prints each mnemonic's seed fingerprint. For each one, export it, decrypt the export with your age identity, write the phrase down, and answer the three words `confirm-backup` asks for:

```bash
zallet -d /path/to/zallet/datadir export-mnemonic --seedfp <fingerprint> > mnemonic.age
zallet -d /path/to/zallet/datadir confirm-backup --seedfp <fingerprint>
```

**Wallet Rescan & Synchronization**

* Start Zallet with `zallet -d /path/to/zallet/datadir start`. It scans the chain through zebrad.
* Your transaction history is already there, because the import copies it from `wallet.dat`. The scan adds what it needs to spend your notes, so balances are not spendable until it finishes.

**7. Verify Balances and Sync**

Once imported, Zallet will connect to your Zebrad node and rescan the blockchain.
When synchronization completes, your balances and transactions should appear exactly as before.

You can follow zebrad's sync in its log: it regularly logs `estimated progress to chain tip` with a `sync_percent` value, and `finished initial sync to chain tip` once it gets there. For the wallet, run:

```bash
zallet -d /path/to/zallet/datadir rpc getwalletstatus
```

zebrad logs to the terminal by default. To keep a log file, add `log_file = "/home/<username>/zebrad.log"` to the `[tracing]` section of `zebrad.toml`, and follow it with `tail -f`.

**8. Troubleshooting**

<div className="overflow-x-auto my-8 rounded-2xl border border-slate-200 dark:border-slate-700">
  <table className="w-full min-w-full border-collapse text-sm">
    <thead className="bg-slate-100 dark:bg-slate-800">
      <tr>
        <th className="px-6 py-4 text-left font-semibold text-slate-900 dark:text-white">Issue</th>
        <th className="px-6 py-4 text-left font-semibold text-slate-900 dark:text-white">Possible Cause</th>
        <th className="px-6 py-4 text-left font-semibold text-slate-900 dark:text-white">Solution</th>
      </tr>
    </thead>
    <tbody>
      <tr className="border-b border-slate-200 dark:border-slate-700 hover:bg-slate-50 dark:hover:bg-slate-900/50">
        <td className="px-6 py-4">Zebrad won't start</td>
        <td className="px-6 py-4">Port in use or bad config</td>
        <td className="px-6 py-4">Check **zebrad.toml** and use a free port</td>
      </tr>
      <tr className="border-b border-slate-200 dark:border-slate-700 hover:bg-slate-50 dark:hover:bg-slate-900/50">
        <td className="px-6 py-4">Slow sync</td>
        <td className="px-6 py-4">Network congestion</td>
        <td className="px-6 py-4">Ensure stable internet, restart Zebrad</td>
      </tr>
      <tr className="border-b border-slate-200 dark:border-slate-700 hover:bg-slate-50 dark:hover:bg-slate-900/50">
        <td className="px-6 py-4">Wallet missing transactions</td>
        <td className="px-6 py-4">Partial key import</td>
        <td className="px-6 py-4">Re-import keys or rescan in Zallet</td>
      </tr>
      <tr className="border-b border-slate-200 dark:border-slate-700 hover:bg-slate-50 dark:hover:bg-slate-900/50">
        <td className="px-6 py-4">Zallet can't connect to node</td>
        <td className="px-6 py-4">Node not running or wrong endpoint</td>
        <td className="px-6 py-4">Start Zebrad and verify correct RPC port</td>
      </tr>
      <tr className="border-b border-slate-200 dark:border-slate-700 hover:bg-slate-50 dark:hover:bg-slate-900/50">
        <td className="px-6 py-4">Zallet: "requires an [indexer.read_state_service] config section"</td>
        <td className="px-6 py-4">Config made by `migrate-zcash-conf` has no chain settings</td>
        <td className="px-6 py-4">Add the `[indexer]` and `[indexer.read_state_service]` settings from step 6, and run a zebrad built with the `indexer` feature</td>
      </tr>
      <tr className="border-b border-slate-200 dark:border-slate-700 hover:bg-slate-50 dark:hover:bg-slate-900/50">
        <td className="px-6 py-4">Zallet crashes</td>
        <td className="px-6 py-4">Outdated build</td>
        <td className="px-6 py-4">Update to latest release from GitHub</td>
      </tr>
    </tbody>
  </table>
</div>

**9. Conclusion**

Migrating from zcashd to Zebrad and Zallet gives you a faster, safer, and more modern Zcash experience.
With Rust-based security, modular design, and better tooling, this setup ensures your node and wallet remain future-ready as the Zcash ecosystem continues to evolve.

Tip: Keep your wallet keys offline and regularly back up your Zallet data.
Visit [zebra.zfnd.org](https://zebra.zfnd.org) for Zebra, and [The Zallet Book](https://zcash.github.io/zallet/) or the [Zallet repository](https://github.com/zcash/zallet) for Zallet. The [Migrating from zcashd](https://zcash.github.io/zallet/zcashd/index.html) chapter of The Zallet Book is the authoritative reference for step 6.

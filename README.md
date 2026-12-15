# process-top

Top proses Linux by CPU/mem dalam tabel rapi — sekali jalan atau mode
watch, bisa difilter by user/nama, output tabel atau JSON. Hanya
membaca `ps`, tidak mengubah apa pun. Cuma butuh Bash + `ps`
(procps, ada di hampir semua distro).

## Install

```bash
git clone https://github.com/ardi969/process-top.git
cd process-top
chmod +x process-top
# opsional: taruh di PATH
sudo cp process-top /usr/local/bin/
```

## Contoh pakai

```bash
process-top                     # 15 proses %CPU tertinggi
process-top --sort mem -n 10    # 10 proses %MEM tertinggi
process-top --sort rss          # urut memori resident terbesar
process-top -u hamdan           # hanya proses milik user hamdan
process-top --name firefox      # hanya yang namanya mengandung "firefox"
process-top --min-cpu 10        # hanya %CPU >= 10
process-top --watch 2           # refresh tiap 2 detik (Ctrl-C berhenti)
process-top --json              # output JSON buat di-pipe ke jq / script
```

Contoh output:

```
    PID  USER           %CPU   %MEM        RSS         TIME  COMMAND
    101  root           55.0    2.0  200.0 MiB     02:00:00  heavy-worker
    102  hamdan         12.5    8.0    1.0 GiB  1-03:00:00  firefox
    105  hamdan         12.5    1.0   50.0 MiB        45:00  code
```

Kolom: `PID`, `USER`, `%CPU`, `%MEM`, `RSS` (memori resident,
human-readable), `TIME` (lama proses jalan), `COMMAND` (nama proses).
Baris %CPU ≥ 50 diwarnai merah, ≥ 10 kuning (matikan dengan
`--no-color`, atau set env `NO_COLOR`).

Opsi lengkap: `process-top --help`. Sort yang tersedia:
`cpu` (default), `mem`, `rss`, `pid`, `name`, `time`.

Exit code: `0` ada proses tampil, `1` tidak ada yang cocok,
`2` salah pakai — enak buat cron / script pengecekan, misalnya:

```bash
process-top --min-cpu 90 --no-header || echo "tidak ada proses rakus CPU"
```

## Catatan jujur

- `%CPU` dari `ps` adalah **rata-rata selama umur proses**, bukan
  pemakaian sesaat seperti di `top`. Proses yang baru saja melonjak
  bisa terlihat kecil, dan proses tua yang dulu sibuk bisa terlihat
  besar. Buat lonjakan sesaat, pakai `top`/`htop` langsung.
- `COMMAND` adalah nama proses (`comm`), bukan command line lengkap
  dengan argumennya. Itu disengaja: argumen sering memuat path/token
  yang tidak perlu ikut tampil di laporan.

## Test

```bash
bash tests/smoke.sh
```

Smoke test memakai fixture output `ps` (lewat opsi `--input`) plus
satu cek data nyata dari `ps` mesin yang menjalankan test.

## License

MIT — lihat [LICENSE](LICENSE).

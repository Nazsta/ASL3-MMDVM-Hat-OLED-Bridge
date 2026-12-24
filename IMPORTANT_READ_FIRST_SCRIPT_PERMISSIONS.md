# IMPORTANT: How to Make `.sh` Scripts Executable After Downloading (`chmod +x`)

## Why Do You Need `chmod +x`? (Plain-English Explanation)

When you download a `.sh` script file (such as `01_harvest_wpsd_palisade.sh` or `02_install_asl3_mmdvm_hat.sh`) from GitHub onto a Windows PC and then copy it over to a Raspberry Pi, **Linux treats that file as a plain text document by default—not as a runnable program.**

For security reasons, Linux does not automatically allow newly downloaded files to execute commands until you explicitly give them **Execute (`+x`) permission**.

If you try to run a script before doing this (for example, by typing `./01_harvest_wpsd_palisade.sh`), Linux will stop you and display:

```text
-bash: ./01_harvest_wpsd_palisade.sh: Permission denied
```

---

## How to Fix It (Takes 2 Seconds)

Before running either script on your Raspberry Pi, run the **`chmod +x`** ("change mode: add execute permission") command on it once:

### On Your WPSD Palisade SD Card (Before Running Script 1):
```bash
chmod +x 01_harvest_wpsd_palisade.sh
./01_harvest_wpsd_palisade.sh
```

### On Your ASL3 SD Card (Before Running Script 2):
```bash
chmod +x 02_install_asl3_mmdvm_hat.sh
./02_install_asl3_mmdvm_hat.sh
```

*(Note: You only need to run `chmod +x` **once** per script—once you set it, the Raspberry Pi remembers that the file is executable).*

---

## Bonus Tip for Windows Users: Line Endings (`dos2unix` / `sed`)

If you open and edit `02_install_asl3_mmdvm_hat.sh` in **Windows Notepad** before uploading it to your Raspberry Pi, Windows may add invisible carriage-return characters (`\r`) at the end of each line, which can cause a `$'\r': command not found` error on Linux.

* **Best Practice:** Edit the variables directly on your Raspberry Pi using `nano`:
  ```bash
  nano 02_install_asl3_mmdvm_hat.sh
  ```
  *(Press `Ctrl + O`, then `Enter` to save, and `Ctrl + X` to exit).*
* **If you already edited it on Windows:** Run this one-line cleanup command on your Raspberry Pi before running the script:
  ```bash
  sed -i 's/\r$//' 02_install_asl3_mmdvm_hat.sh
  ```

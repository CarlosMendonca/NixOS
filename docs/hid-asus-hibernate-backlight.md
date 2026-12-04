# Upstream Linux Kernel Patch Proposal: `HID: asus: re-initialize keyboard MCU and restore backlight on reset_resume`

## 1. Problem Summary

On ASUS ROG laptops with the USB N-KEY keyboard MCU (confirmed on **ASUS ROG Flow X13 GV302XI**, USB ID `0b05:19b6`, Realtek/ASUS WMI `asus-nb-wmi` + `hid-asus`, Linux `7.3.5`), returning from **S4 hibernation** leaves the keyboard backlight completely unresponsive to brightness changes — whether triggered via `Fn+F2`/`Fn+F3`, GNOME's keyboard brightness slider (UPower), `asusctl leds set`, or direct writes to `/sys/class/leds/asus::kbd_backlight/brightness`.

Software state (`/sys/class/leds/asus::kbd_backlight/brightness`, `UPower`, `asusd`) updates normally without logging errors, but the physical keyboard LEDs do not change.

**Confirmed workaround:** Unloading and reloading `hid_asus` (`modprobe -r hid_asus && modprobe hid_asus`) immediately restores full keyboard backlight control, proving the issue is in `hid-asus`'s resume path rather than `asus-wmi`, UPower, or userspace.

---

## 2. Root Cause Analysis

During S4 hibernation, the laptop powers off completely. On resume, the USB root hub loses power and resets the internal ASUS N-KEY keyboard MCU:

```text
usb usb1: root hub lost power or was reset
usb 1-3: reset full-speed USB device number 2 using xhci_hcd
```

Because the USB device is reset on resume, the USB/HID core invokes `asus_driver.reset_resume` (`asus_reset_resume()`) **instead of** `asus_driver.resume` (`asus_resume()`).

Comparing what `asus_probe()` does on cold boot vs. what `asus_resume()` and `asus_reset_resume()` currently do in `drivers/hid/hid-asus.c` (lines 1490–1516, 1625–1650):

| Step | `asus_probe()` | `asus_resume()` | `asus_reset_resume()` |
| --- | :---: | :---: | :---: |
| `asus_initialize_reports(hdev)` (`"ASUS Tech.Inc."` handshake) | Yes | No | Yes |
| `asus_kbd_get_functions(hdev, ...)` (MCU config cmd `0x5a 0x05 0x20 0x31 0x00 0x08`) | Yes | No | **No** |
| `asus_kbd_disable_oobe(hdev)` (where applicable, e.g. ProArt P16) | Yes | No | **No** |
| `asus_kbd_backlight_set(..., drvdata->kbd_backlight_brightness)` | via `asus-wmi` | Yes | **No** |

Specifically, in `drivers/hid/hid-asus.c`:

```c
static int __maybe_unused asus_resume(struct hid_device *hdev)
{
	struct asus_drvdata *drvdata = hid_get_drvdata(hdev);

	if (drvdata->listener.brightness_set)
		asus_kbd_backlight_set(&drvdata->listener, drvdata->kbd_backlight_brightness);

	return 0;
}

static int __maybe_unused asus_reset_resume(struct hid_device *hdev)
{
	struct asus_drvdata *drvdata = hid_get_drvdata(hdev);

	if (!drvdata->tp)
		asus_initialize_reports(hdev);

	if (drvdata->tp)
		return asus_start_multitouch(hdev);

	return 0;
}
```

Two things are missing from `asus_reset_resume()` after a cold USB power-loss reset:
1. It never re-sends the MCU configuration command (`0x05 0x20 0x31 0x00 0x08`, performed in `asus_kbd_get_functions()` during `asus_kbd_register_leds()`, plus `asus_kbd_disable_oobe()` on models that require it) needed by ASUS N-KEY MCUs after losing power before accepting `0xba 0xc5 0xc4` brightness reports.
2. It returns `0` without chaining into `asus_resume(hdev)`, so `drvdata->kbd_backlight_brightness` is never restored onto the newly reset MCU.

---

## 3. Proposed Patch (`drivers/hid/hid-asus.c`)

Keep `asus_kbd_register_leds()`'s registration logic in `.probe()`, extract the repeatable MCU keyboard-backlight initialization into a small helper `asus_kbd_init_backlight()`, and call it from both `asus_kbd_register_leds()` and `asus_reset_resume()`, chaining `asus_reset_resume()` into `asus_resume()` for non-touchpad devices.

```diff
From: Carlos Mendonca <CarlosMendonca@users.noreply.github.com>
Subject: [PATCH] HID: asus: re-initialize keyboard backlight and restore brightness on reset_resume

After S4 hibernation, the USB root hub loses power and resets the ASUS
N-KEY keyboard MCU (e.g. 0b05:19b6 on the ASUS ROG Flow X13 GV302XI).
The HID core therefore invokes asus_reset_resume() rather than
asus_resume().

Currently, asus_reset_resume() calls asus_initialize_reports() to resend
the "ASUS Tech.Inc." handshake, but neither re-sends the MCU
configuration command (0x05 0x20 0x31 0x00 0x08) performed during
asus_kbd_register_leds() nor chains into asus_resume() to restore
drvdata->kbd_backlight_brightness. As a result, keyboard backlight
control stops responding until hid_asus is unloaded and reloaded.

Factor out the post-handshake keyboard MCU setup (configuration query
and OOBE disable where applicable) into asus_kbd_init_backlight() and
call it in asus_reset_resume() when a backlight listener is registered,
then chain into asus_resume() to restore the previous brightness level.

Signed-off-by: Carlos Mendonca <CarlosMendonca@users.noreply.github.com>
---
 drivers/hid/hid-asus.c | 34 +++++++++++++++++++++++++++-------
 1 file changed, 27 insertions(+), 7 deletions(-)

diff --git a/drivers/hid/hid-asus.c b/drivers/hid/hid-asus.c
index XXXXXXX..XXXXXXX 100644
--- a/drivers/hid/hid-asus.c
+++ b/drivers/hid/hid-asus.c
@@ -980,26 +980,35 @@ static bool asus_has_report_id(struct hid_device *hdev, u16 report_id)
 	return false;
 }
 
+static int asus_kbd_init_backlight(struct hid_device *hdev)
+{
+	unsigned char kbd_func;
+	int ret;
+
+	/* Send MCU configuration command and query supported keyboard functions */
+	ret = asus_kbd_get_functions(hdev, &kbd_func, FEATURE_KBD_REPORT_ID);
+	if (ret < 0)
+		return ret;
+
+	/* Check for backlight support */
+	if (!(kbd_func & SUPPORT_KBD_BACKLIGHT))
+		return -ENODEV;
+
+	if (dmi_match(DMI_PRODUCT_FAMILY, "ProArt P16")) {
+		ret = asus_kbd_disable_oobe(hdev);
+		if (ret < 0)
+			return ret;
+	}
+
+	return 0;
+}
+
 static int asus_kbd_register_leds(struct hid_device *hdev)
 {
 	struct asus_drvdata *drvdata = hid_get_drvdata(hdev);
 	struct usb_interface *intf;
 	struct usb_device *udev;
-	unsigned char kbd_func;
 	int ret;
 
-	/* Get keyboard functions */
-	ret = asus_kbd_get_functions(hdev, &kbd_func, FEATURE_KBD_REPORT_ID);
-	if (ret < 0)
-		return ret;
-
-	/* Check for backlight support */
-	if (!(kbd_func & SUPPORT_KBD_BACKLIGHT))
-		return -ENODEV;
-
-	if (dmi_match(DMI_PRODUCT_FAMILY, "ProArt P16")) {
-		ret = asus_kbd_disable_oobe(hdev);
-		if (ret < 0)
-			return ret;
-	}
+	ret = asus_kbd_init_backlight(hdev);
+	if (ret < 0)
+		return ret;
 
 	if ((drvdata->quirks & QUIRK_ROG_ALLY_XPAD) && hid_is_usb(hdev)) {
@@ -1506,13 +1515,24 @@ static int __maybe_unused asus_reset_resume(struct hid_device *hdev)
 {
 	struct asus_drvdata *drvdata = hid_get_drvdata(hdev);
 
-	if (!drvdata->tp)
-		asus_initialize_reports(hdev);
-
 	if (drvdata->tp)
 		return asus_start_multitouch(hdev);
 
-	return 0;
+	asus_initialize_reports(hdev);
+
+	if (drvdata->listener.brightness_set) {
+		int ret = asus_kbd_init_backlight(hdev);
+		if (ret < 0)
+			hid_warn(hdev, "Failed to re-initialize backlight on resume: %d\n", ret);
+	}
+
+	return asus_resume(hdev);
 }
 
 static int asus_probe(struct hid_device *hdev, const struct hid_device_id *id)
```

---

## 4. Pre-Submission Verification Checklist

Before emailing the patch upstream, build and test it directly on the GV302XI (e.g., via an out-of-tree `hid_asus.ko` override or `hid.git` branch):

1. **Confirm callback execution:** Add a temporary `hid_info()` in `asus_resume()` and `asus_reset_resume()` to verify that S4 hibernation triggers `asus_reset_resume()` (and not only `asus_resume()`). If `asus_resume()` is ever invoked without `reset_resume` on a platform where the USB device still lost state, `asus_initialize_reports()` may also need to be considered or USB `USB_QUIRK_RESET_RESUME` investigated.
2. **Confirm `hid_hw_raw_request()` safety in `reset_resume`:** Verify no warnings/lockdep splats or `-ETIMEDOUT` errors occur when `asus_kbd_get_functions()` runs synchronously inside `asus_reset_resume()` right after USB reset (and check whether a brief retry/delay is needed for the N-KEY MCU).
3. **Test both sleep paths:**
   - Plain `s2idle` suspend → resume: verify brightness restores and `Fn+F2`/`Fn+F3` + GNOME slider work.
   - S4 hibernation (`systemctl hibernate`) → resume: verify brightness restores automatically and `Fn+F2`/`Fn+F3` + GNOME slider work without reloading `hid_asus`.
4. **Run kernel checks:**
   ```bash
   ./scripts/checkpatch.pl --strict 0001-HID-asus-re-initialize-keyboard-backlight-and-restor.patch
   ```

---

## 5. Upstream Submission Details

From `MAINTAINERS` (`HID CORE LAYER`):

- **Tree:** `git://git.kernel.org/pub/scm/linux/kernel/git/hid/hid.git` (typically target the `for-next` branch)
- **To:**
  - Jiri Kosina `<jikos@kernel.org>`
  - Benjamin Tissoires `<bentiss@kernel.org>`
- **Cc:**
  - `linux-input@vger.kernel.org`
  - `linux-kernel@vger.kernel.org`
  - Recent `drivers/hid/hid-asus.c` contributors (obtain via `./scripts/get_maintainer.pl drivers/hid/hid-asus.c`)

### Hardware Info to Include in Cover Letter / Bug Report
- **Model:** ASUS ROG Flow X13 GV302XI (`DMI_SYS_VENDOR="ASUSTeK COMPUTER INC."`, `DMI_PRODUCT_NAME="ROG Flow X13 GV302XI_GV302XI"`)
- **Keyboard USB HID:** `0b05:19b6` (`ASUSTek Computer, Inc. N-KEY Device`)
- **Reproduced on:** Linux `7.3.5` (NixOS 26.05)
- **Symptoms:** After S4 hibernation resume (`usb usb1: root hub lost power or was reset` / `usb 1-3: reset full-speed USB device`), writes to `/sys/class/leds/asus::kbd_backlight/brightness` succeed in software but have no physical effect until `modprobe -r hid_asus && modprobe hid_asus`.

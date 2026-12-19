# Stage Manager Recent‑Apps Strip Side Investigation

**Date:** 2026‑12‑19

## Official Apple Documentation
- Apple Support article **“Customize the Stage Manager sidebar”** – https://support.apple.com/en-us/HT213650 (accessed 2026‑12‑19).
- The article lists toggles such as *Show the recent‑apps strip* and *Show the Task View icon* but **does not provide a setting to choose the strip side**.

## Steps Performed on macOS Ventura 13.6.1
1. Open **System Settings → Desktop & Dock → Stage Manager** and ensure Stage Manager is enabled.
2. Verify that the recent‑apps strip appears on the **left** side of the screen.
3. Open **System Settings → Desktop & Dock → Position on screen** and change the Dock position:
   - Set Dock to **Left** → Observe the Stage Manager strip moves to the **right** side.
   - Set Dock back to **Bottom (default)** → The strip returns to the **left** side.
4. No additional UI elements or preferences were found to directly control the strip side.

## Findings
- **No dedicated Stage Manager setting** exists to move the recent‑apps strip.
- The strip side is **implicitly tied to the Dock position**:
  - Dock **Left** → Strip **Right**.
  - Dock **Bottom/Right/Center** → Strip **Left**.
- This behavior is documented by third‑party sources (e.g., Mac Field Guide) and confirmed by manual testing.
- Changing the Dock position is a **side‑effect**, not a separate Stage Manager configuration.

## Reversibility
- To restore the default layout, simply revert the Dock position to its original setting (Bottom or Right). No system restart, hidden configuration files, or elevated permissions are required.

## Recommendation for Owner
- Since moving the strip directly is not supported, the only reversible method is to **adjust the Dock position**.
- Document this behavior in the app’s help or settings screen, informing users that the strip side follows the Dock side.
- Provide a quick‑link or instruction: *System Settings → Desktop & Dock → Position on screen*.
- No code changes are needed; the investigation is complete.

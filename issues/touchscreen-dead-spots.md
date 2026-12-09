# Touchscreen misses taps (on the couch)

**Status:** ℹ️ Not a bug: grounding, made worse by a screen protector

Taps sometimes did nothing, mostly when using the device on a couch. **It only started after a
screen protector was fitted**; before that the same unit had no missed taps.

- Touchscreen: ELAN9038 `04F3:2A1C` (i2c, hid-multitouch). No kernel errors, only the harmless
  "IRQ triggered but there's no data".
- `libinput debug-events` showed the missed taps **never reached evdev**, so the controller
  didn't detect them at all.
- It's much better when held in hand or **touching the metal frame**. That points to grounding: a
  capacitive panel on a floating, ungrounded device loses sensitivity. Plugging in the charger helps for the same reason.
- The **screen protector** puts extra distance and a dielectric layer between the finger and the
  sensor, which weakens the touch signal. With good grounding the panel still detects it; on an
  ungrounded device (on the couch, not holding the frame) the weaker signal falls below the
  controller's threshold. A thinner protector, or none, is the real fix; grounding is the workaround.

If dead spots stay in the same place no matter how you hold the device, suspect a digitizer hardware fault instead.

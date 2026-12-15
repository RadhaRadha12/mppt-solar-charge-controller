# MPPT Solar Charge Controller

A maximum power point tracking (MPPT) charge controller that gets more power from a solar panel into a battery. I designed and simulated the controller in MATLAB/Simulink and drew the hardware schematic in EasyEDA.

## Hardware (schematic in `hardware/`)

- **Controller:** Arduino Nano (ATmega328P)
- **Power stage:** synchronous buck converter with IRFZ44Z MOSFETs, driven by an IR2104 half-bridge gate driver, 33 µH inductor, SB540 Schottky diode
- **Supply rails:** LM7809 and LM7805 regulators
- **Protection:** P6KE36CA TVS diodes, 1N4007
- **User interface:** push button, red/yellow/green status LED

## How MPPT works

The panel's power depends on its operating voltage. The controller keeps adjusting the buck converter's PWM duty cycle and watches whether the power goes up or down. It then moves the duty cycle toward the maximum power point.

## Open the schematic

In [EasyEDA](https://easyeda.com/editor): **File → Open → EasyEDA…** and choose `hardware/MPPT_schematic_easyeda.json`.

<!-- TODO: add the Simulink model, firmware and test photos -->

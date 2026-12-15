# MPPT Solar Charge Controller

**My role:** team lead and PCB designer (team project).

A maximum power point tracking (MPPT) charge controller that gets more power from a solar panel into a battery. The hardware was designed in EasyEDA (2024) and the control was simulated in MATLAB/Simulink.

![MPPT schematic](https://image.easyeda.com/histories/d557c1ac9ca747cbb066525e18714a20.png)

## Hardware

- **Controller:** Arduino Nano (ATmega328P), reading panel voltage, battery voltage and current on its analog pins
- **Power stage:** synchronous buck converter with IRFZ44Z MOSFETs (Q2, Q3), driven by an IR2104 half-bridge gate driver with bootstrap supply; 33 µH / 5 A inductor, 220 µF output capacitor
- **Reverse-current block:** IRFZ44Z (Q1) on the panel side, SB540 Schottky diode to the battery
- **Current sensing:** ACS712 hall-effect current sensor
- **Load output:** MOSFET switch (Q4) controlled by the Arduino, so the load can be cut off
- **Protection:** fuses on panel and battery side, MXP6KE36CA TVS diodes
- **Supply rails:** LM7809 and LM7805 regulators
- **User interface:** push button, red / yellow / green status LEDs, I2C header (SCL/SDA) for a display

## How MPPT works

The panel's power depends on its operating voltage. The controller keeps adjusting the buck converter's PWM duty cycle and watches whether the power goes up or down, then moves the duty cycle toward the maximum power point.

## Open the schematic

In [EasyEDA](https://easyeda.com/editor): **File → Open → EasyEDA…** and choose `hardware/MPPT_schematic_easyeda.json`.

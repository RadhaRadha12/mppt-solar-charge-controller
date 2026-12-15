# MPPT Solar Charge Controller

**My role:** team lead and PCB designer (team project).

A maximum power point tracking (MPPT) charge controller that gets more power from a solar panel into a battery. The hardware was designed in EasyEDA (Jan–Feb 2024), and tested on a breadboard.

![MPPT schematic](https://image.easyeda.com/histories/d557c1ac9ca747cbb066525e18714a20.png)

## PCB layout

The design is split into two boards: a **power board** (buck stage, current sensing, protection) and a **controller board** built around the Arduino Nano. They connect through a 5-pin header (H1).

### Power board

Routed board, about 85 × 66 mm, through-hole parts. The EasyEDA project holds four layout versions; this is the routed one.

![MPPT power board, routed PCB](https://image.easyeda.com/histories/376573cb2b304497afd2e1ab6d58054c.png)

<details>
<summary>Earlier layout versions and the power-board schematic</summary>

| First routing | Second routing |
|---|---|
| ![v1](https://image.easyeda.com/histories/ed1f14b0f8174a0ebb2a744996cc9758.png) | ![v2](https://image.easyeda.com/histories/d9041943f8904df8a8110d35cf51f89b.png) |

![Power board schematic](https://image.easyeda.com/histories/6e4cc49942b647e0b2fb0c9e8cd940ab.png)

</details>

### Controller board

Two-layer board that carries the Arduino Nano.

| | |
|---|---|
| ![Controller board layout 1](mppt-solar-charge-controller/media/pcb-controller-board-1.png) | ![Controller board layout 2](mppt-solar-charge-controller/media/pcb-controller-board-2.png) |

## Build

Boards etched in copper by hand (Feb 2024):

![Etched PCBs](mppt-solar-charge-controller/media/etched-pcbs-photo.jpg)

Breadboard prototype under test (60 s video): **[▶ watch on Google Drive](https://drive.google.com/file/d/172WLj6KVy9Daa-QtPjgauscijLOeWOFB/view)** (a copy is also in `mppt-solar-charge-controller/media/`)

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

## Files

| Path | What it is |
|---|---|
| `mppt-solar-charge-controller/hardware/MPPT_schematic_easyeda.json` | Full schematic, EasyEDA source |
| `mppt-solar-charge-controller/media/` | Controller-board layouts, photo of the etched boards, breadboard test video |

To open the schematic in [EasyEDA](https://easyeda.com/editor): **File → Open → EasyEDA…** and choose `mppt-solar-charge-controller/hardware/MPPT_schematic_easyeda.json`.

## Simulation (added December 2026)

A MATLAB simulation of the controller was added later, in December 2026, and is not part of the original project files: PV panel model, synchronous buck converter and a Perturb & Observe MPPT loop. It uses the schematic's real part values (L1, C1, IRFZ44Z, ACS712, divider). In the test it tracked **99.6 %** of the available power using the Nano's real sensor readings, against 79 % with the panel wired straight to the battery. It also flagged a design issue: at full sun the 33 µH L1 peaks at about 5.6 A, above its 5 A rating, so about 100 µH is suggested.

![MPPT simulation](simulation/results/mppt_time_response.png)

Details, results and how to run it: [`simulation/`](simulation/README.md)

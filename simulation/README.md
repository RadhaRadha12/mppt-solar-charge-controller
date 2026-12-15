# MPPT simulation (MATLAB)

> **Added in December 2026.** This simulation was written after the project, to study the controller in more depth. It is not part of the original 2024 project files.

`mppt_po_sim.m` simulates the charge controller with an averaged model:

**PV panel → synchronous buck converter → 12 V battery**, with a **Perturb & Observe (P&O)** MPPT loop adjusting the duty cycle every 10 ms, the way it would run on the Arduino Nano.

| Part | Model |
|---|---|
| PV panel | Single-diode model, 36 cells, ~50 W (Voc 21.6 V, Isc 3.1 A), solved with Newton's method |
| Buck stage | Averaged inductor-current and input-capacitor equations, 33 µH inductor (from the schematic), IRFZ44Z on-resistance |
| Battery | 12.6 V source with 50 mΩ internal resistance |
| MPPT | P&O, step 0.005 in duty cycle, 10 ms update |
| Test | Irradiance 1000 W/m² → step down to 600 → ramp up to 900 |

Panel, capacitor and battery values are typical assumptions for a 50 W / 12 V system. They are set at the top of the script.

## Run it

```matlab
mppt_po_sim
```

Plain MATLAB, no toolboxes needed. Tested on MATLAB R2025b; takes about 30 s. Plots are saved to `results/`.

## Results

| | |
|---|---|
| Maximum power at 1000 W/m² | 49.7 W at 17.6 V |
| P&O tracking efficiency over the test | **97.7 %** |
| Panel wired straight to the battery (no MPPT) | 78.9 % of the available power |

![Time response](results/mppt_time_response.png)

![P-V curves](results/mppt_pv_curves.png)

**What the plots show**

- After start-up the controller climbs to the maximum power point in about 0.25 s and then oscillates in small steps around it, which is normal for P&O.
- When irradiance drops suddenly, the operating voltage hardly moves, because the maximum-power voltage of a panel depends mostly on temperature, not on sunlight.
- While irradiance is **ramping up**, P&O drifts the wrong way: the power rises because of the sun, the algorithm thinks its last step helped, and keeps stepping in the same direction. This is a well-known weakness of plain P&O. Incremental conductance, or a P&O that checks the change in current as well, avoids it.

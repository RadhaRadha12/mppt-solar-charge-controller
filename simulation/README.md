# MPPT simulation (MATLAB)

> **Added in December 2026.** This simulation was written after the project, to study the controller in more depth. It is not part of the original 2024 project files.

`mppt_po_sim.m` simulates the charge controller with an averaged model:

**PV panel → synchronous buck converter → 12 V battery**, with a **Perturb & Observe (P&O)** MPPT loop adjusting the duty cycle every 10 ms, the way it would run on the Arduino Nano.

| Part | Model |
|---|---|
| PV panel | Single-diode model, 36 cells, ~50 W (Voc 21.6 V, Isc 3.1 A), solved with Newton's method |
| Buck stage | Averaged inductor-current and input-capacitor equations, using the schematic's L1, C1 and Q1–Q4 values |
| Battery | 12.6 V source with 50 mΩ internal resistance |
| MPPT | P&O, step 0.005 in duty cycle, 10 ms update |
| Test | Irradiance 1000 W/m² → step down to 600 → ramp up to 900 |

Panel and battery values are typical assumptions for a 50 W / 12 V system. They are set at the top of the script.

## Hardware → simulation parameters

Values marked **schematic** are read from `hardware/MPPT_schematic_easyeda.json`. Values marked **datasheet** come from that part's datasheet. Everything marked **assumed** is a typical value, because the part isn't on the schematic or its value isn't fixed by the design.

| Part (schematic ref) | Value | Simulation parameter | Source |
|---|---|---|---|
| L1 inductor | 33 µH, 5 A | `cv.L`, `cv.Lmax` | schematic |
| C1 capacitor (panel side) | 100 µF, 50 V | `cv.Cin` | schematic (which side it sits on is inferred from its 50 V rating) |
| Q1–Q4 IRFZ44Z MOSFETs | 13.9 mΩ max | `cv.Rds` | schematic + datasheet |
| U2 IR2104 gate driver | drives the high/low MOSFETs | modelled as ideal switching | schematic |
| P1 ACS712 current sensor | 185 mV/A (5 A version) | `meas.acsSens`, `meas.acsNoise` | schematic + datasheet |
| R2 / R1 voltage divider | 100 kΩ / 20 kΩ (6:1, 30 V full scale) | `meas.Vdiv` | schematic values; the divider connection is inferred |
| U1 Arduino Nano ADC | 10-bit, 5 V | `meas.adcLSB` | schematic + datasheet |
| PWM frequency | 31.25 kHz | `cv.fs` | assumed (Nano Timer1 default for fast PWM) |
| Solar panel | 50 W, Voc 21.6 V, Isc 3.1 A | `pv.*` | assumed |
| Battery | 12 V lead-acid, 50 mΩ | `bat.*` | assumed |

With `meas.on`, the P&O loop doesn't see the true panel power. It sees what the Nano would read: 16 averaged ADC readings of the divider and the ACS712, with their noise and the 26 mA-per-count resolution. Set `IDEAL_MEAS = true` before running to compare with perfect sensors.

## Design changes suggested by the simulation

These are recommendations from the simulation. None of them are built or tested on hardware.

1. **L1 is too small and runs past its rating.** At full sun the inductor ripple is 3.5 A peak-to-peak on a 3.8 A average, so the peak is about **5.6 A, above L1's 5 A rating**, and the core may saturate. Use about **100 µH rated ≥ 6 A** at 31.25 kHz, or about 50 µH if the PWM is raised to 62.5 kHz.
2. **Measurement resolution limits how finely P&O can track.** One ADC count is 26 mA of current, about 0.45 W at 17 V. Average many readings per step (the sim uses 16), or use a current-sense amplifier with more gain.
3. **Plain P&O drifts while the sunlight is changing.** Incremental conductance, or P&O with a variable step size, would track ramps better.

## Run it

```matlab
mppt_po_sim
```

Plain MATLAB, no toolboxes needed. Tested on MATLAB R2025b; takes about 30 s. Plots are saved to `results/`.

## Results

| | |
|---|---|
| Maximum power at 1000 W/m² | 49.7 W at 17.6 V |
| P&O tracking efficiency over the test | **99.6 %** with the Nano's real sensor readings (97.7 % with perfect sensors) |
| Panel wired straight to the battery (no MPPT) | 78.9 % of the available power |
| Converter efficiency (conduction losses only) | 98.7 % |
| Inductor ripple at 31.25 kHz | 3.5 A peak-to-peak on a 3.8 A average, **peak 5.6 A vs L1's 5 A rating** |

![Time response](results/mppt_time_response.png)

![P-V curves](results/mppt_pv_curves.png)

**What the plots show**

- After start-up the controller climbs to the maximum power point in about 0.25 s and then oscillates in small steps around it, which is normal for P&O.
- When irradiance drops suddenly, the operating voltage hardly moves, because the maximum-power voltage of a panel depends mostly on temperature, not on sunlight.
- While irradiance is **ramping up**, P&O drifts the wrong way: the power rises because of the sun, the algorithm thinks its last step helped, and keeps stepping in the same direction. This is a well-known weakness of plain P&O. Incremental conductance, or a P&O that checks the change in current as well, avoids it.

## Model and equations

- **PV panel (single-diode model):** `I = Iph − I0·(exp((V + I·Rs)/(n·Ns·Vt)) − 1) − (V + I·Rs)/Rsh`, with `Iph = Isc·G/1000`. The equation is implicit in `I`, so it is solved with Newton's method at every step. `I0` is set so the panel gives `Voc` at 1000 W/m².
- **Buck converter (averaged over one switching period):**
  `L·diL/dt = D·Vpv − Vbat − iL·(RL + Rds,on + Rbat)` and `Cin·dVpv/dt = Ipv − D·iL`.
  The buck draws `D·iL` from the panel on average, which is why a larger duty cycle pulls the panel voltage down (`Vpv ≈ Vbat/D`).
- **P&O rule:** every 10 ms compare measured power and voltage with the last period. If both moved the same way (`ΔP·ΔV > 0`), keep raising the voltage (lower `D`); otherwise reverse.
- **Numerics:** semi-implicit Euler with a 2 µs step, far below the LC time constant (~0.13 ms).

## Limitations

- Averaged model: it shows the controller and the power flow, not the switching ripple, dead time or switching losses. The ripple is estimated separately from `ΔI = (Vpv − Vbat)·D/(L·fs)`.
- Fixed cell temperature (25 °C), and an ideal battery voltage source.

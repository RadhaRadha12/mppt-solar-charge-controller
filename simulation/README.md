# MPPT simulation (MATLAB)

> **Added in December 2026.** This simulation was written after the project, to study the controller in more depth. It is not part of the original 2024 project files.

The charge controller is simulated twice, with the same equations and part values:

- **Simulink model** (main version): [`simulink/mppt_model.slx`](simulink/), built and run by `simulink/build_mppt_model.m` and `simulink/run_mppt_model.m`.
- **MATLAB script**: `mppt_po_sim.m`, used to cross-check the Simulink model and for the P-V curve plot.

Both are averaged models of the power path in the schematic:

**Panel → F1 → ACS712 → C1 → Q1 (reverse-blocking MOSFET) → Q2/Q3 synchronous buck (IR2104 driver) → L1 → C2 → D4 Schottky → battery**

A **Perturb & Observe (P&O)** MPPT loop adjusts the PWM duty cycle every 10 ms, the way it would run on the Arduino Nano.

## Simulink model

![Simulink model](simulink/results/mppt_simulink_model.png)

| Block | What it models |
|---|---|
| PV panel (single-diode) | MATLAB Function: panel current from voltage and irradiance (Newton solve) |
| C1 current → 1/C1 → Vpv | panel-side capacitor C1: `C1·dVpv/dt = Ipv − D·iL` |
| Buck switch node (averaged) | average voltage across L1: `D·(Vpv − Rq1·Ipv) − Vo − iL·(Rds + RL) − Vsw` (Vsw = switching + IR2104 dead-time loss) |
| 1/L1 → iL | inductor L1 current |
| C2 current → 1/C2 → Vo | output capacitor C2: `C2·dVo/dt = iL − Ibat` |
| D4 Schottky + battery | D4 conducts forward only: `Ibat = max(0, (Vo − E − Vf0)/(Rd + Rbat))` |
| A0 / A1 sample + Arduino Nano P&O MPPT | 10 ms sampling, ADC + ACS712 readings, P&O step on the duty cycle |

![Simulink results](simulink/results/mppt_simulink_results.png)

The Simulink model and the script agree: **99.4 % tracking** (99.3 % in the script) and **94.5 % power-stage efficiency** in both.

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
| Q1 IRFZ44Z (reverse blocking, in series with the panel) | 13.9 mΩ max | `cv.Rq1` | schematic + datasheet |
| Q2 / Q3 IRFZ44Z (high / low-side switches) | 13.9 mΩ max | `cv.Rds` | schematic + datasheet |
| C2 output capacitor | 220 µF | `cv.Co` | schematic |
| D4 SB540 Schottky (output to battery) | ~0.5 V at 4 A | `d4.Vf0`, `d4.Rd` | schematic + datasheet |
| Q4 load switch, D3 1N4007, R4/C3 snubber, LEDs | — | not modelled | schematic |
| U2 IR2104 gate driver | drives Q2/Q3 from the Nano's PWM; 520 ns dead time, during which Q3's body diode (~0.9 V) carries the current | `cv.td`, `cv.Vsd` | schematic + IR2104 datasheet (dead time); body-diode drop typical |
| Q2 / Q3 switching transitions | ~200 ns turn-on + turn-off in total | `cv.tsw` | **estimated**: the schematic shows no gate-resistor value |
| P1 ACS712 current sensor | 185 mV/A (5 A version) | `meas.acsSens`, `meas.acsNoise` | schematic + datasheet |
| R2 / R1 voltage divider | 100 kΩ / 20 kΩ (6:1, 30 V full scale) | `meas.Vdiv` | schematic values; the divider connection is inferred |
| U1 Arduino Nano ADC | 10-bit, 5 V | `meas.adcLSB` | schematic + datasheet |
| PWM frequency | 31.25 kHz | `cv.fs` | assumed (Nano Timer1 default for fast PWM) |
| Solar panel | 50 W, Voc 21.6 V, Isc 3.1 A | `pv.*` | assumed |
| Battery | 12 V lead-acid, 50 mΩ | `bat.*` | assumed |

With `meas.on`, the P&O loop doesn't see the true panel power. It sees what the Nano would read: 16 averaged ADC readings of the divider and the ACS712, with their noise and the 26 mA-per-count resolution. Set `IDEAL_MEAS = true` before running to compare with perfect sensors.

## Design changes suggested by the simulation

These are recommendations from the simulation. None of them are built or tested on hardware.

1. **L1 is too small and runs past its rating.** At full sun the inductor ripple is about 3.3 A peak-to-peak on a 3.7 A average, so the peak is about **5.3 A, above L1's 5 A rating**, and the core may saturate. Use about **100 µH rated ≥ 6 A** at 31.25 kHz, or about 50 µH if the PWM is raised to 62.5 kHz.
2. **Measurement resolution limits how finely P&O can track.** One ADC count is 26 mA of current, about 0.45 W at 17 V. Average many readings per step (the sim uses 16), or use a current-sense amplifier with more gain.
3. **Plain P&O drifts while the sunlight is changing.** Incremental conductance, or P&O with a variable step size, would track ramps better.
4. **D4 costs about 4 % of the power.** It stops the battery feeding back into the converter, but its ~0.5 V drop is the largest single loss. A MOSFET-based ideal-diode controller would recover most of it.
5. **D3 is a 1N4007, a slow rectifier diode** (reverse recovery of microseconds). At 31 kHz it switches too slowly. A Schottky or fast-recovery diode, or simply relying on Q3 with the IR2104's dead time, would suit this position better.

## Run it

```matlab
cd simulink
build_mppt_model   % creates mppt_model.slx (already included)
run_mppt_model     % runs it, prints results, saves plots to simulink/results
```

Needs Simulink (no extra toolboxes). The script version needs plain MATLAB only: `mppt_po_sim`. Tested on MATLAB R2025b.

## Results

| | |
|---|---|
| Maximum power at 1000 W/m² | 49.7 W at 17.6 V |
| P&O tracking efficiency over the test | **99.3 %** with the Nano's real sensor readings (98.1 % with perfect sensors, see below) |
| Panel wired straight to the battery (no MPPT) | 78.9 % of the available power |
| Power-stage efficiency, panel to battery (conduction, switching and dead-time losses) | **94.5 %**: D4's ~0.5 V drop is the biggest loss; switching and dead time cost about 0.3 W |
| Inductor ripple at 31.25 kHz | 3.3 A peak-to-peak on a 3.7 A average, **peak 5.3 A vs L1's 5 A rating** |

![Time response](results/mppt_time_response.png)

![P-V curves](results/mppt_pv_curves.png)

**What the plots show**

- After start-up the controller climbs to the maximum power point in about 0.25 s and then oscillates in small steps around it, which is normal for P&O.
- When irradiance drops suddenly, the operating voltage hardly moves, because the maximum-power voltage of a panel depends mostly on temperature, not on sunlight.
- While irradiance is **ramping up**, P&O drifts the wrong way: the power rises because of the sun, the algorithm thinks its last step helped, and keeps stepping in the same direction. This is a well-known weakness of plain P&O. Incremental conductance, or a P&O that checks the change in current as well, avoids it.
- **Why perfect sensors score lower than real ones here:** with perfect sensors the drift during the ramp shows clearly (about 92 % tracking during the ramp, 99.98 % elsewhere). With the Nano's real readings, the measurement noise (about 0.1–0.4 W) is much larger than the power gained from the sun in one 10 ms step (about 0.03 W), so the steps become partly random and the drift is hidden. Noise is not a real advantage: it also makes the controller wander at steady sunlight (99.8–99.9 % instead of 99.98 %).

## Model and equations

- **PV panel (single-diode model):** `I = Iph − I0·(exp((V + I·Rs)/(n·Ns·Vt)) − 1) − (V + I·Rs)/Rsh`, with `Iph = Isc·G/1000`. The equation is implicit in `I`, so it is solved with Newton's method at every step. `I0` is set so the panel gives `Voc` at 1000 W/m².
- **Buck converter (averaged over one switching period):**
  `L·diL/dt = D·(Vpv − Rq1·Ipv) − Vo − iL·(RL + Rds,on) − Vsw`, where `Vsw = ½·Vpv·tsw·fs + 2·td·fs·Vsd` lumps the switching-transition loss and the dead-time loss (body diode conducting) into an average voltage drop, `C1·dVpv/dt = Ipv − D·iL` and `C2·dVo/dt = iL − Ibat`, with D4 passing current only forward.
  The buck draws `D·iL` from the panel on average, which is why a larger duty cycle pulls the panel voltage down (`Vpv ≈ Vbat/D`).
- **P&O rule:** every 10 ms compare measured power and voltage with the last period. If both moved the same way (`ΔP·ΔV > 0`), keep raising the voltage (lower `D`); otherwise reverse.
- **Numerics:** semi-implicit Euler with a 2 µs step, far below the LC time constant (√(L1·C2) ≈ 85 µs).

## Limitations

- Averaged model: it shows the controller and the power flow, not the switching ripple itself. Switching and dead-time losses are included as an average voltage drop, with an estimated 200 ns switching time. Ripple adds about 0.04 W of extra conduction loss (`ΔI²/12·R`), which is left out. The ripple is estimated separately from `ΔI = (Vpv − Vo)·D/(L·fs)`.
- Fixed cell temperature (25 °C), and an ideal battery voltage source.

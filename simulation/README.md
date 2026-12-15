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
| Converter efficiency (conduction losses only) | 98.7 % |
| Inductor ripple at 31.25 kHz | 3.6 A peak-to-peak on a 3.8 A average |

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
- **P&O rule:** every 10 ms compare average power and voltage with the last period. If both moved the same way (`ΔP·ΔV > 0`), keep raising the voltage (lower `D`); otherwise reverse.
- **Numerics:** semi-implicit Euler with a 2 µs step, far below the LC time constant (~0.13 ms).

## Limitations

- Averaged model: it shows the controller and the power flow, not the switching ripple, dead time or switching losses. The ripple is estimated separately from `ΔI = (Vpv − Vbat)·D/(L·fs)`.
- That estimate shows the 33 µH inductor is small for a 31 kHz PWM: the ripple is almost as large as the average current. A larger inductor (~100 µH) or a higher PWM frequency would cut it.
- Fixed cell temperature (25 °C), and an ideal battery voltage source.

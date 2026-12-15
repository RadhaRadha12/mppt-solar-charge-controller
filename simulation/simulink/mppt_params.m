%% Parameters for mppt_model.slx (added Dec 2026)
% Shared values for the Simulink model. Part references are from
% hardware/MPPT_schematic_easyeda.json; see ../README.md for sources.

% PV panel: single-diode model, 36 cells, ~50 W (assumed panel)
pv.Ns  = 36;  pv.Isc = 3.10;  pv.Voc = 21.6;  pv.n = 1.30;
pv.Rs  = 0.25;  pv.Rsh = 250;
pv.Vt  = 1.380649e-23 * 298.15 / 1.602176634e-19;
pv.a   = pv.n * pv.Ns * pv.Vt;
pv.I0  = pv.Isc / (exp(pv.Voc / pv.a) - 1);

% Power stage (schematic parts)
cv.Cin  = 100e-6;    % C1  100 uF / 50 V, panel side
cv.Rq1  = 0.0139;    % Q1  IRFZ44Z reverse-blocking MOSFET (in series with the panel)
cv.Rds  = 0.0139;    % Q2/Q3 IRFZ44Z high/low-side switches (driven by U2 IR2104)
cv.L    = 33e-6;     % L1  33 uH / 5 A
cv.Lmax = 5.0;
cv.RL   = 0.040;     % L1 winding resistance (assumed)
cv.Co   = 220e-6;    % C2  220 uF output capacitor
cv.fs   = 31.25e3;   % PWM on D9 / Timer1 (assumed)
cv.tsw  = 200e-9;      % Q2/Q3 switching transition time, turn-on + turn-off (estimated: IR2104 gate drive, no gate resistor value on the schematic)
cv.td   = 520e-9;      % U2 IR2104 internal dead time (datasheet typ.)
cv.Vsd  = 0.9;         % Q3 body-diode drop during dead time (typ.; IRFZ44Z datasheet max 1.3 V)
d4.Vf0  = 0.35;      % D4  SB540 Schottky: Vf = Vf0 + Rd*I  (~0.5 V at 4 A)
d4.Rd   = 0.04;
bat.E   = 12.6;  bat.R = 0.050;   % 12 V battery (assumed)

% Measurement chain on the Arduino Nano
meas.on      = 1;                     % 0 = perfect sensors
meas.Vdiv    = (100e3 + 20e3)/20e3;   % R2/R1 -> A0
meas.adcLSB  = 5/1023;
meas.acsSens = 0.185;                 % P1 ACS712-05B on A1
meas.acsNoise= 0.004;
meas.nAvg    = 16;

% P&O controller
mppt.Ts = 10e-3;  mppt.dD = 0.005;  mppt.D0 = 0.62;  mppt.Dmin = 0.10;  mppt.Dmax = 0.95;

% Irradiance test profile (W/m^2)
irr.t = [0 0.9999 1.0 1.8 2.4 3.0];
irr.G = [1000 1000 600 600 900 900];
Tend  = 3.0;

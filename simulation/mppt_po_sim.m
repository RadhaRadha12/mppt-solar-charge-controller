%% MPPT solar charge controller: averaged-model simulation (added Dec 2026)
% -------------------------------------------------------------------------
% Simulation written in December 2026 as a follow-up to the hardware
% project. It is NOT part of the original college project files.
%
% System:  PV panel -> C1 -> Q1 (reverse blocking) -> Q2/Q3 synchronous buck
%          -> L1 -> C2 -> D4 Schottky -> 12 V battery   (as in the schematic)
% Control: Perturb & Observe (P&O) MPPT on the buck duty cycle,
%          as it would run on the Arduino Nano.
%
% Values from the EasyEDA schematic: L1 = 33 uH / 5 A, C1 = 100 uF / 50 V
% (taken as the panel-side capacitor), Q1-Q4 = IRFZ44Z, P1 = ACS712 current
% sensor, R2/R1 = 100k/20k voltage divider into the Nano's 10-bit ADC.
% Panel, battery and PWM frequency are typical assumptions for a 50 W /
% 12 V system. See README.md for the full part-to-parameter table.
%
% Run:  mppt_po_sim      (plots are also saved to ./results)
% -------------------------------------------------------------------------
if ~exist('SHOW_FIGS', 'var'), SHOW_FIGS = true; end
clearvars -except SHOW_FIGS IDEAL_MEAS
here   = fileparts(mfilename('fullpath'));
outDir = fullfile(here, 'results');
if ~exist(outDir, 'dir'), mkdir(outDir); end

%% 1. PV panel: single-diode model, 36 cells (typical 50 W panel)
pv.Ns   = 36;          % cells in series
pv.Isc  = 3.10;        % short-circuit current at STC [A]
pv.Voc  = 21.6;        % open-circuit voltage at STC [V]
pv.n    = 1.30;        % diode ideality factor
pv.Rs   = 0.25;        % series resistance [ohm]
pv.Rsh  = 250;         % shunt resistance [ohm]
pv.Vt   = 1.380649e-23 * 298.15 / 1.602176634e-19;   % thermal voltage at 25 C
pv.a    = pv.n * pv.Ns * pv.Vt;
pv.I0   = pv.Isc / (exp(pv.Voc / pv.a) - 1);          % saturation current

%% 2. Synchronous buck converter + battery
cv.L    = 33e-6;       % L1 from schematic [H]
cv.Lmax = 5.0;         % L1 current rating from schematic [A]
cv.RL   = 0.040;       % inductor DCR [ohm] (assumed)
cv.Rds  = 0.0139;      % Q2/Q3 IRFZ44Z on-resistance (datasheet max) [ohm]
cv.Rq1  = 0.0139;      % Q1 IRFZ44Z reverse-blocking MOSFET in series with the panel [ohm]
cv.Co   = 220e-6;      % C2 output capacitor from schematic [F]
d4.Vf0  = 0.35;  d4.Rd = 0.04;   % D4 SB540 Schottky: Vf = Vf0 + Rd*I (~0.5 V at 4 A)
cv.Cin  = 100e-6;      % C1 from schematic, panel side [F]
cv.fs   = 31.25e3;     % PWM frequency [Hz] (Arduino Timer1, 16 MHz / 512; assumed)
cv.tsw  = 200e-9;      % Q2/Q3 switching transition time, turn-on + turn-off (estimated: IR2104 gate drive, no gate resistor value on the schematic)
cv.td   = 520e-9;      % U2 IR2104 internal dead time (datasheet typ.)
cv.Vsd  = 0.9;         % Q3 body-diode drop during dead time (typ.; IRFZ44Z datasheet max 1.3 V)
bat.E   = 12.6;        % battery open-circuit voltage [V]
bat.R   = 0.050;       % battery internal resistance [ohm]

%% 2b. Measurement chain on the Arduino Nano (from the schematic parts)
meas.on      = ~(exist('IDEAL_MEAS', 'var') && IDEAL_MEAS);   % IDEAL_MEAS = true -> perfect sensors
meas.Vdiv    = (100e3 + 20e3)/20e3;% R2/R1 divider: 6x -> 30 V full scale
meas.adcLSB  = 5/1023;             % 10-bit ADC, 5 V reference [V]
meas.acsSens = 0.185;              % ACS712-05B sensitivity [V/A]
meas.acsNoise= 0.004;              % ACS712 output noise, 1 sigma [V] (~21 mV p-p)
meas.nAvg    = 16;                 % readings averaged per MPPT step
rng(5);

%% 3. P&O controller (runs every Tmppt, like a loop on the Arduino)
Tmppt   = 10e-3;       % MPPT update period [s]
dD      = 0.005;       % duty-cycle step
D       = 0.62;        % starting duty cycle
Dmin    = 0.10;  Dmax = 0.95;

%% 4. Irradiance profile (W/m^2): steps and a cloud ramp
Tend = 3.0;  dt = 2e-6;
G_of_t = @(t) 1000*(t < 1.0) + 600*(t >= 1.0 & t < 1.8) + ...
              (600 + 300*(t - 1.8)/0.6).*(t >= 1.8 & t < 2.4) + 900*(t >= 2.4);

%% 5. Time-stepping (averaged model, semi-implicit Euler)
N    = round(Tend/dt);
nLog = 200;                                   % log every 200 steps (0.4 ms)
nL   = floor(N/nLog);
log_t = zeros(nL,1); log_v = log_t; log_i = log_t; log_iL = log_t;
log_D = log_t; log_G = log_t; log_P = log_t; log_Po = log_t;

vpv = pv.Voc;  iL = 0;  ipv = 0;  vo = bat.E;   % C1 pre-charged to Voc, C2 at battery voltage
sumP = 0; sumV = 0; sumI = 0; cnt = 0; Pprev = 0; Vprev = 0;
stepsPerMppt = round(Tmppt/dt);
k_log = 0;
for k = 1:N
    t   = k*dt;
    G   = G_of_t(t);
    ipv = pv_current(vpv, G, pv, ipv);
    % inductor current (battery side), then PV capacitor voltage
    ibat = max(0, (vo - bat.E - d4.Vf0)/(d4.Rd + bat.R));    % D4 conducts forward only
    Vsw = (iL > 0) * (0.5*vpv*cv.tsw*cv.fs + 2*cv.td*cv.fs*cv.Vsd);   % switching + dead-time losses as an average voltage drop
    diL = (D*(vpv - cv.Rq1*ipv) - vo - iL*(cv.RL + cv.Rds) - Vsw) / cv.L;
    iL  = iL + dt*diL;
    vo  = vo + dt*(iL - ibat)/cv.Co;
    dv  = (ipv - D*iL) / cv.Cin;
    vpv = max(vpv + dt*dv, 0);

    sumP = sumP + vpv*ipv;  sumV = sumV + vpv;  sumI = sumI + ipv;  cnt = cnt + 1;
    if mod(k, stepsPerMppt) == 0            % ---- P&O step ----
        V = sumV/cnt;  I = sumI/cnt;
        if meas.on                          % what the Nano actually reads
            Vadc = round((V/meas.Vdiv + 0.002*randn(meas.nAvg,1))/meas.adcLSB);
            Iadc = round((2.5 + meas.acsSens*I + meas.acsNoise*randn(meas.nAvg,1))/meas.adcLSB);
            V = mean(Vadc)*meas.adcLSB*meas.Vdiv;
            I = (mean(Iadc)*meas.adcLSB - 2.5)/meas.acsSens;
        end
        P = V*I;
        if (P - Pprev) * (V - Vprev) > 0    % power rose while V rose
            D = D - dD;                      % -> raise V (lower D)
        else
            D = D + dD;                      % -> lower V (raise D)
        end
        D = min(max(D, Dmin), Dmax);
        Pprev = P; Vprev = V; sumP = 0; sumV = 0; sumI = 0; cnt = 0;
    end
    if mod(k, nLog) == 0
        k_log = k_log + 1;
        log_t(k_log) = t;  log_v(k_log) = vpv;  log_i(k_log) = ipv;
        log_iL(k_log) = iL; log_D(k_log) = D;   log_G(k_log) = G;
        log_P(k_log) = vpv*ipv;
        log_Po(k_log) = ibat*(bat.E + ibat*bat.R);   % power into the battery
    end
end

%% 6. Reference: true maximum power and a "no MPPT" direct connection
Gu   = unique(round(log_G));
Pmp_tab = zeros(size(Gu));  Vmp_tab = Pmp_tab;
for j = 1:numel(Gu)
    [Pmp_tab(j), Vmp_tab(j)] = find_mpp(Gu(j), pv);
end
Pmp = interp1(Gu, Pmp_tab, log_G);
Vdirect = bat.E + 0.2;                      % panel clamped near battery voltage
Pdirect = arrayfun(@(g) Vdirect*pv_current(Vdirect, g, pv, 0), log_G);

settle = log_t > 0.15;                      % ignore start-up
eta_track = trapz(log_t(settle), log_P(settle)) / trapz(log_t(settle), Pmp(settle));
eta_dir   = trapz(log_t(settle), Pdirect(settle)) / trapz(log_t(settle), Pmp(settle));
fprintf('\n--- MPPT simulation results ---\n');
fprintf('MPP at 1000 W/m^2      : %.1f W at %.2f V\n', Pmp_tab(end), Vmp_tab(end));
fprintf('P&O tracking efficiency: %.1f %%\n', 100*eta_track);
fprintf('Direct battery connect : %.1f %% of available power\n', 100*eta_dir);
eta_conv = trapz(log_t(settle), log_Po(settle)) / trapz(log_t(settle), log_P(settle));
fprintf('Power stage efficiency : %.1f %% (Q1, Q2/Q3, L1, D4 conduction + Q2/Q3 switching and dead-time losses)\n', 100*eta_conv);
% Sanity check of the averaged model: inductor ripple at the operating point
Dop = mean(log_D(log_t > 0.5 & log_t < 1));  Vop = mean(log_v(log_t > 0.5 & log_t < 1));
Vout = bat.E + 0.5 + 0.05*4;                 % approx. C2 voltage at full sun (battery + D4 drop)
dI  = (Vop - Vout) * Dop / (cv.L * cv.fs);
Iavg = mean(log_iL(log_t > 0.5 & log_t < 1));
fprintf('Inductor ripple at MPP: %.1f A peak-to-peak at %.2f kHz (avg current %.1f A)\n', dI, cv.fs/1e3, Iavg);
fprintf('Inductor peak current : %.1f A vs L1 rating %.1f A\n', Iavg + dI/2, cv.Lmax);
Lneed = (Vop - Vout)*Dop/(0.3*Iavg*cv.fs);
fprintf('L for 30%% ripple      : %.0f uH at %.2f kHz, %.0f uH at 62.5 kHz\n', 1e6*Lneed, cv.fs/1e3, 1e6*Lneed*cv.fs/62.5e3);
fprintf('Current resolution    : %.0f mA per ADC count (ACS712-05B on 10-bit ADC)\n', 1e3*meas.adcLSB/meas.acsSens);

%% 7. Plots
vis = 'on'; if ~SHOW_FIGS, vis = 'off'; end
f1 = figure('Color','w','Visible',vis,'Position',[100 100 900 700]);
set_light(f1);
tiledlayout(f1, 4, 1, 'TileSpacing','compact');
nexttile; plot(log_t, log_G, 'LineWidth', 1.4); ylabel('G (W/m^2)'); grid on;
title('MPPT with Perturb & Observe: PV -> synchronous buck -> 12 V battery');
nexttile; plot(log_t, Pmp, 'k--', log_t, log_P, 'b', log_t, Pdirect, 'r:', 'LineWidth', 1.2);
ylabel('PV power (W)'); legend('Available (MPP)', 'P&O MPPT', 'No MPPT (direct)', 'Location','southwest'); grid on;
nexttile; plot(log_t, log_v, 'LineWidth', 1.2); ylabel('V_{PV} (V)'); grid on;
nexttile; yyaxis left;  plot(log_t, log_D, 'LineWidth', 1.2); ylabel('Duty D');
          yyaxis right; plot(log_t, log_iL, 'LineWidth', 1.0); ylabel('i_{L1} (A)'); ylim([0 6]);
xlabel('Time (s)'); grid on;
exportgraphics(f1, fullfile(outDir, 'mppt_time_response.png'), 'Resolution', 150);

f2 = figure('Color','w','Visible',vis,'Position',[150 150 800 450]); set_light(f2); hold on;
cols = containers.Map([600 900 1000], {[0.85 0.33 0.10], [0.93 0.69 0.13], [0 0.45 0.74]});
for j = 1:numel(Gu)
    if ~ismember(Gu(j), [600 900 1000]), continue; end
    Vs = linspace(0, pv.Voc + 0.5, 300);
    Ps = Vs .* arrayfun(@(v) pv_current(v, Gu(j), pv, 0), Vs);
    plot(Vs, Ps, 'Color', cols(Gu(j)), 'LineWidth', 1.3, 'DisplayName', sprintf('%d W/m^2', Gu(j)));
    plot(Vmp_tab(j), Pmp_tab(j), 'o', 'Color', cols(Gu(j)), 'MarkerFaceColor', cols(Gu(j)), 'HandleVisibility','off');
end
plot(log_v(settle), log_P(settle), '.', 'Color', [0.3 0.3 0.3], 'MarkerSize', 3, 'DisplayName', 'Operating points');
xline(Vdirect, 'r:', 'Battery voltage', 'HandleVisibility','off');
xlabel('Panel voltage (V)'); ylabel('Panel power (W)'); ylim([0 inf]); grid on;
legend('Location','northwest'); title('P-V curves and where the controller operated');
text(7.6, 36, {'P&O drifts the wrong way', 'while irradiance ramps up'}, 'FontSize', 8);
exportgraphics(f2, fullfile(outDir, 'mppt_pv_curves.png'), 'Resolution', 150);

%% ---------------------------------------------------------------------
function I = pv_current(V, G, pv, Iguess)
% Single-diode PV model solved with a few Newton steps.
    Iph = pv.Isc * G/1000;
    I = Iguess;
    for it = 1:6
        e  = exp((V + I*pv.Rs)/pv.a);
        f  = Iph - pv.I0*(e - 1) - (V + I*pv.Rs)/pv.Rsh - I;
        df = -pv.I0*e*pv.Rs/pv.a - pv.Rs/pv.Rsh - 1;
        I  = I - f/df;
    end
    I = max(I, 0);
end

function [Pmax, Vmp] = find_mpp(G, pv)
    Vs = linspace(0, pv.Voc + 0.5, 4000);
    Ps = Vs .* arrayfun(@(v) pv_current(v, G, pv, 0), Vs);
    [Pmax, k] = max(Ps);  Vmp = Vs(k);
end

function set_light(f)
% Force a light figure theme (MATLAB R2025a+ may default to dark mode).
    if exist('theme', 'file') == 2 || exist('theme', 'builtin') == 5
        try, theme(f, 'light'); catch, end
    end
end

%% Run mppt_model.slx, check results, save plots and a model picture (added Dec 2026)
here = fileparts(mfilename('fullpath'));  cd(here);
mdl = 'mppt_model';
if ~exist(fullfile(here, [mdl '.slx']), 'file'), build_mppt_model; end
mppt_params;
load_system(mdl);
out = sim(mdl);
outDir = fullfile(here, 'results');  if ~exist(outDir, 'dir'), mkdir(outDir); end

t  = out.Vpv.Time;  Vpv = out.Vpv.Data(:);  Ipv = interp1(out.Ipv.Time, out.Ipv.Data(:), t);
G  = interp1(out.G.Time, out.G.Data(:), t);  D = interp1(out.D.Time, out.D.Data(:), t, 'previous');
iL = interp1(out.iL.Time, out.iL.Data(:), t);  Pbat = interp1(out.Pbat.Time, out.Pbat.Data(:), t);
Ppv = Vpv.*Ipv;

% maximum available power at each irradiance (same panel equations)
Gu = unique(round(G));  Pmp = zeros(size(Gu));
for j = 1:numel(Gu)
    Vs = linspace(0, pv.Voc, 3000);  Ps = Vs.*arrayfun(@(v) pv_I(v, Gu(j), pv), Vs);  Pmp(j) = max(Ps);
end
PmpT = interp1(Gu, Pmp, round(G));
ok = t > 0.15;
fprintf('\n--- Simulink MPPT model results ---\n');
fprintf('Tracking efficiency   : %.1f %%\n', 100*trapz(t(ok), Ppv(ok))/trapz(t(ok), PmpT(ok)));
fprintf('Power stage efficiency: %.1f %% (panel -> battery, incl. Q1, Q2/Q3, L1, D4)\n', 100*trapz(t(ok), Pbat(ok))/trapz(t(ok), Ppv(ok)));
w = t > 0.5 & t < 1;
fprintf('At 1000 W/m^2: panel %.1f W at %.2f V, battery gets %.1f W, D = %.3f\n', mean(Ppv(w)), mean(Vpv(w)), mean(Pbat(w)), mean(D(w)));

f = figure('Color','w','Position',[100 100 900 650]);  try, theme(f,'light'); catch, end
tiledlayout(f, 3, 1, 'TileSpacing','compact');
nexttile; plot(t, PmpT, 'k--', 'LineWidth', 1.2); hold on; plot(t, Ppv, 'b', 'LineWidth', 1.1); plot(t, Pbat, 'Color', [0 0.6 0.3], 'LineWidth', 1.1);
ylabel('Power (W)'); legend('Available (MPP)', 'Panel', 'Into battery', 'Location', 'southwest'); grid on;
title('Simulink model: MPPT charge controller');
nexttile; plot(t, Vpv, 'LineWidth', 1.2); ylabel('V_{PV} (V)'); grid on;
nexttile; yyaxis left; plot(t, D, 'LineWidth', 1.1); ylabel('Duty D');
yyaxis right; plot(t, iL, 'LineWidth', 1.1); ylabel('i_{L1} (A)'); xlabel('Time (s)'); grid on;
exportgraphics(f, fullfile(outDir, 'mppt_simulink_results.png'), 'Resolution', 150);
print(['-s' mdl], '-dpng', '-r150', fullfile(outDir, 'mppt_simulink_model.png'));

function I = pv_I(V, G, pv)
    Iph = pv.Isc*G/1000;  I = Iph;
    for k = 1:25
        e = exp((V + I*pv.Rs)/pv.a);
        f = Iph - pv.I0*(e - 1) - (V + I*pv.Rs)/pv.Rsh - I;
        df = -pv.I0*e*pv.Rs/pv.a - pv.Rs/pv.Rsh - 1;
        I = I - f/df;
    end
    I = max(I, 0);
end

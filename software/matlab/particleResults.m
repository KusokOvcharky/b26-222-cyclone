function [P,E] = particleResults(b,pct)
% Каждая строка — одна сфера. Формула (8) описывает всю фракцию.
if nargin<2
    pct=NaN;
    if isfield(b,'options') && isfield(b.options,'filterEfficiencyPct')
        pct=b.options.filterEfficiencyPct;
    end
end
validateattributes(pct,{'numeric'},{'scalar','real'});
assert(isnan(pct) || (pct>=0 && pct<=100),'Эффективность фильтра должна быть от 0 до 100 %.');
n = numel(b.status);
g = b.grain;
d = g.diameterM*1e6;
c = caseCN15(b.airConfig,b.airConfig.Q,d,g.densityKgM3);
mass = repmat(g.massKg*1e6,n,1);
bottom = ismember(b.status,["пылевыпуск","на дне"]);
active = b.status=="в потоке";
filter = b.status=="достиг фильтра";
pos = reshape(b.xyz_m(end,:,:),3,[])'*1000;
P = table((1:n)',repmat(d,n,1),mass,b.status,b.stopTime_s,b.pipeEntry_s, ...
    b.boxEntry_s,b.wallHits,pos(:,1),pos(:,2),pos(:,3),mass.*bottom, ...
    'VariableNames',{'id','diameter_um','mass_mg','status','time_s','pipe_s','box_s', ...
    'wallHits','x_mm','y_mm','z_mm','collected_mg'});
E.time_s = b.time_s(end);
E.d50_um = c.d50_um;
E.eta8_pct = c.eta8_pct;
E.input_mg = sum(mass);
E.bottom_mg = sum(P.collected_mg);
E.active_mg = sum(mass(active));
E.filterContact_mg = sum(mass(filter));
E.inFlow = nnz(active);
E.eta10_pct = 100*E.bottom_mg/E.input_mg;
E.complete = ~any(active);
E.finalMassEfficiency_pct = NaN;
if E.complete, E.finalMassEfficiency_pct=E.eta10_pct; end
% Раздельные исходы. Первое достижение фильтра завершает траекторию.
% Улавливание после контакта рассчитывается как математическое ожидание.
screen = b.status=="на липком экране";
escaped = ismember(b.status,["двигатель","устье трубы","возврат на вход"]);
assert(all(bottom | active | filter | screen | escaped),'Неизвестный исход частицы.');
E.hasFilter = isfield(b.airConfig,'filterK') && b.airConfig.filterK>0;
if ~E.hasFilter
    assert(~any(filter),'Есть контакт с отсутствующим фильтром.');
    pct=NaN;
end
E.secondaryEfficiency_pct = pct;
E.screen_mg = sum(mass(screen));
E.screen_pct = 100*E.screen_mg/E.input_mg;
E.filterCount = nnz(filter);
E.filterContact_pct = 100*E.filterContact_mg/E.input_mg;
E.uncollectedExit_mg = sum(mass(escaped));
P.screen_mg = mass.*screen;
P.filterCapturedExpected_mg = zeros(n,1);
P.filterCapturedExpected_mg(filter) = mass(filter)*(pct/100);
P.filterPassedExpected_mg = mass.*filter-P.filterCapturedExpected_mg;
E.filterCapturedExpected_mg = sum(P.filterCapturedExpected_mg);
E.filterPassedExpected_mg = sum(P.filterPassedExpected_mg);
E.filterGain_pp = 100*E.filterCapturedExpected_mg/E.input_mg;
E.beforeFilter_pct = 100*(E.bottom_mg+E.screen_mg)/E.input_mg;
E.systemToDate_pct = E.beforeFilter_pct+E.filterGain_pp;
% Интервал к текущему моменту не включает ещё движущуюся массу.
if isnan(E.systemToDate_pct)
    E.systemMin_pct = E.beforeFilter_pct;
    E.systemMax_pct = E.beforeFilter_pct+E.filterContact_pct;
else
    E.systemMin_pct = E.systemToDate_pct;
    E.systemMax_pct = E.systemToDate_pct;
end
E.finalSystem_pct = NaN;
if E.complete, E.finalSystem_pct=E.systemToDate_pct; end
balance = E.bottom_mg+E.screen_mg+E.filterContact_mg+E.active_mg+E.uncollectedExit_mg;
assert(abs(balance-E.input_mg)<1e-9*E.input_mg,'Нарушен баланс масс.');
end

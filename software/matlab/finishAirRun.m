function data = finishAirRun(folder)
% Единая проверка конечных полей для оконного и пакетного запуска.
data = cycloneResult(folder);
assert(~isempty(data.p) && ~isempty(data.U) && all(isfinite( ...
    [data.cyclonePa data.filterPa data.boxPa data.totalPa data.motorQ])), ...
    'Конечное поле или измерения неполны.');
writelines(data.cfg.caseKey,fullfile(folder,'completed.txt'));
end

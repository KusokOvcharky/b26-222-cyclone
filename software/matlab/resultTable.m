function [rows,sections,formula] = resultTable(r)
flowCheck = limit(r.flowOK,'≥ 0,70');
if r.flowAtLimit, flowCheck = '0,70 в пределах невязки'; end
rows = {
    'Q на входе',format(r.inletQ),'м³/мин','';
    'Q через пылевыпуск',format(r.dustQ),'м³/мин','+ из циклона';
    'Невязка расхода',format(r.balanceQ),'м³/мин','вход − двигатель − низ';
    'Q на торце трубы',format(r.pipeQ),'м³/мин','';
    'Q через фильтр',format(r.filterQ),'м³/мин','';
    'Q у двигателя',format(r.motorQ),'м³/мин',flowCheck;
    'Δp стат. вход → двигатель',format(r.staticDropPa),'Па',limit(r.staticOK,'≤ 530');
    'Δp полн. вход → двигатель',format(r.stagnationDropPa),'Па',limit(r.stagnationOK,'≤ 530');
    'Δp циклона',format(r.cyclonePa),'Па','статическое';
    'Скачок на фильтре',format(r.filterPa),'Па','поле OpenFOAM';
    'Фильтр при Qф',format(r.filterAtFlowPa),'Па','ρKQф|Qф|, Qф в м³/с';
    'Вклад короба',format(r.boxPa),'Па','статическое'};
names = {'Вход в циклон';'Торец центральной трубы';'Перед фильтром';'После фильтра';'Выход к двигателю'};
sections = [names arrayfun(@format,r.sectionPa(:),'UniformOutput',false)];
formula = {'Циклон, формулы (4)–(6)',format(r.formCyclonePa),'';
    'Фильтр, ρKQ² при общем Q',format(r.formFilterPa),'Q в м³/с';
    'Циклон + фильтр, формула (9)',format(r.formTotalPa),limit(r.formPressureOK,'≤ 530')};
end

function s = format(x)
if isfinite(x), s = sprintf('%.10g',x); else, s = 'Нет данных'; end
end

function s = limit(value,rule)
if isnan(value), s = [rule ' · нет данных'];
elseif value, s = [rule ' · выполнено'];
else, s = [rule ' · не выполнено'];
end
end

function results = coffeeStudy(count,duration)
% Сравнение фракций кофе на одном поле воздуха. Ничего не перезаписывает.
% T = coffeeStudy(); writetable(T,'my_study.csv')
if nargin<1, count = 96; end
if nargin<2, duration = .2; end
folder = fullfile(fileparts(mfilename('fullpath')),'runs','D060_Q150_20261209_164930_coarse');
assert(isfile(fullfile(folder,'completed.txt')),'Не найдено архивное поле 60 мм / 1,5 м³/мин.');
r = cycloneResult(folder);
assert(r.cfg.Dmm==60 && r.cfg.Q==1.5 && ~isempty(r.phi) && r.time==10, ...
    'Для серии нужен снимок 10 с с phi при D=60 мм и Q=1,5 м³/мин.');
diameters = [1 2 5 10 29 107 229 500];
cases = ["base","halfStep","fluctuations"];
results = table();
for model = cases
    step = 1e-4;
    if model=="halfStep", step = step/2; end
    for d = diameters
        b = coffeeParticles(r,d/2000,'coffee',count,duration,maxStep=step, ...
            dispersion=(model=="fluctuations"),seed=60,detail=false);
        pipe = isfinite(b.pipeEntry_s);
        box = isfinite(b.boxEntry_s);
        assert(all(~box | (pipe & b.pipeEntry_s<=b.boxEntry_s)), ...
            'Обнаружено попадание в короб в обход трубы.');
        labels = ["пылевыпуск","на липком экране","достиг фильтра", ...
            "двигатель","возврат на вход","в потоке"];
        totals = sum(b.status==labels,1);
        assert(sum(totals)==count && sum(totals(2:4))<=nnz(box),'Нарушен баланс частиц.');
        row = table(model,d,count,duration,step,nnz(pipe),nnz(box),100*mean(box), ...
            totals(1),totals(2),totals(3),totals(4),totals(5),totals(6), ...
            'VariableNames',{'model','diameter_um','N','duration_s','maxStep_s', ...
            'enteredPipe','enteredBox','box_pct','bottom','screen','filter', ...
            'motor','returnInlet','inFlow'});
        row.initialMass_mg = count*b.grain.massKg*1e6;
        row.bottomMass_mg = totals(1)*b.grain.massKg*1e6;
        results = [results;row]; %#ok<AGROW>
        fprintf('%s d=%g um: pipe %d, box %d, bottom %d, in flow %d / %d\n', ...
            model,d,nnz(pipe),nnz(box),totals(1),totals(end),count);
    end
end
end

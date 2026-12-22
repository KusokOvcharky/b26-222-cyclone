function r = cycloneResult(folder)
% Измерения относятся к одному выбранному моменту и к его собственной сетке.
cfg = jsondecode(fileread(fullfile(folder,'caseConfig.json')));
r.cfg = cfg;
r.time = cfg.endTime;
r.folder = folder;
r.mesh = readPolyMesh(folder);
r.p = []; r.U = []; r.phi = [];
r.dustQ = NaN; r.balanceQ = NaN;
r.sectionPa = nan(1,5); % вход, устье, перед фильтром, за фильтром, двигатель
r.inletQ = NaN; r.pipeQ = NaN; r.filterQ = NaN; r.motorQ = NaN;
r.cyclonePa = NaN; r.filterPa = NaN; r.boxPa = NaN; r.totalPa = NaN;
r.formFilterPa = NaN;
r.filterAtFlowPa = NaN;
r.stagnationDropPa = NaN;
box = isfield(r.mesh.patch,'filterFront');
m = r.mesh;
last = @(field) airFieldFile(folder,cfg.endTime,field);
% Старые сокращённые архивы содержат интегралы в CSV без поля phi или p.
balance = fullfile(folder,'air_balance.csv');
if isfile(balance)
    air = readtable(balance);
    assert(abs(air.time_s(end)-cfg.endTime)<1e-8,'Неверное конечное время баланса.');
    r.inletQ = -60*air.inlet_m3s(end);
    r.pipeQ = 60*air.top_m3s(end);
    r.cyclonePa = air.dp_Pa(end);
    if box && ismember('motor_m3s',air.Properties.VariableNames)
        r.motorQ = 60*air.motor_m3s(end);
        r.filterQ = 60*air.filter_m3s(end);
        r.totalPa = air.total_Pa(end);
        r.filterPa = air.filter_Pa(end);
        r.boxPa = air.box_Pa(end);
        r.sectionPa([1 2 5]) = [air.inlet_p_Pa(end) air.pipe_p_Pa(end) air.motor_p_Pa(end)];
    end
end
if isfile(last('U'))
    rawU = fileread(last('U'));
    assert(isequal(dimensions(rawU),[0 1 -1 0 0 0 0]),'Ожидалась скорость в м/с.');
    r.U = vectors(rawU,'internalField',m.n);
end
if box
    pipe = readtable(fullfile(folder,'geometry','pipeFaces.csv'));
end
if isfile(last('phi'))
    rawPhi = fileread(last('phi'));
    assert(isequal(dimensions(rawPhi),[0 3 -1 0 0 0 0]),'Ожидался объёмный поток phi.');
    % Положительный поток направлен из owner. Не заменяем phi средним U.
    r.phi = nan(size(m.owner));
    r.phi(1:numel(m.nei)) = expand(foamScalar(rawPhi,'internalField'),numel(m.nei));
    for key=string(fieldnames(m.patch))'
        ids = m.patch.(key);
        if ~isempty(ids), r.phi(ids) = patchValues(rawPhi,char(key),m); end
    end
    assert(all(isfinite(r.phi)),'Неполное поле потоков через грани.');
    r.inletQ = -60*sum(r.phi(m.patch.inlet));
    outletQ = 60*sum(r.phi(m.patch.outlet));
    r.dustQ = 60*sum(r.phi(m.patch.dustOutlet));
    r.balanceQ = r.inletQ-outletQ-r.dustQ;
    if box
        r.motorQ = outletQ;
        r.filterQ = 60*sum(r.phi(m.patch.filterFront));
        r.pipeQ = 60*sum(r.phi(pipe.ids));
    else
        r.pipeQ = outletQ;
    end
end
if isfile(last('p'))
    rawP = fileread(last('p'));
    dims = dimensions(rawP);
    if isequal(dims,[0 2 -2 0 0 0 0])
        factor = cfg.rho;
    else
        assert(isequal(dims,[1 -1 -2 0 0 0 0]),'Неизвестная размерность давления.');
        factor = 1;
    end
    r.p = factor*expand(foamScalar(rawP,'internalField'),m.n);
    pMean = @(name) factor*areaMean(patchValues(rawP,name,m),m.area(m.patch.(name)));
    r.sectionPa(1) = pMean('inlet');
    pOut = pMean('outlet');
    if box
        r.sectionPa(2) = areaMean(pipe.w.*r.p(pipe.low)+(1-pipe.w).*r.p(pipe.high),pipe.area);
        r.sectionPa(3:5) = [pMean('filterFront') pMean('filterBack') pOut];
        jump = foamScalar(patchBlock(rawP,'filterFront'),'jump');
        r.filterPa = -factor*areaMean(expand(jump,numel(m.patch.filterFront)),m.area(m.patch.filterFront));
        r.totalPa = r.sectionPa(1)-pOut;
        % Полное давление усредняем по прямому потоку через вход и выход.
        if ~isempty(r.U) && ~isempty(r.phi)
            p0in = flowMean(rawP,rawU,'inlet',m,r.phi,-1,factor,cfg.rho);
            p0out = flowMean(rawP,rawU,'outlet',m,r.phi,1,factor,cfg.rho);
            r.stagnationDropPa = p0in-p0out;
        end
        r.boxPa = (r.sectionPa(2)-r.sectionPa(3))+(r.sectionPa(4)-pOut);
        assert(abs(diff(r.sectionPa(3:4))+r.filterPa)<1e-6*max(1,max(abs(r.sectionPa))), ...
            'Давление на сторонах фильтра не согласуется со скачком поля.');
    else
        r.sectionPa(2) = pOut;
    end
    r.cyclonePa = r.sectionPa(1)-r.sectionPa(2);
end
% Формулы (4)–(6), (9) и коэффициент из табл. 1. Знак по направлению потока.
theory = caseCN15(cfg,cfg.Q,107,600);
r.formCyclonePa = theory.cyclonePa;
if box && isfield(cfg,'filterK')
    % На стр. 16 для формулы (9) Q общий. CFD с открытым низом показан отдельно.
    r.formFilterPa = cfg.rho*cfg.filterK*(cfg.Q/60)^2;
    qf = r.filterQ/60;
    r.filterAtFlowPa = cfg.rho*cfg.filterK*qf*abs(qf);
end
r.formTotalPa = r.formCyclonePa+r.formFilterPa;
% totalPa и pressureOK сохранены для чтения прежними скриптами (статический перепад).
r.staticDropPa = r.totalPa;
r.staticOK = underLimit(r.staticDropPa);
r.pressureOK = r.staticOK;
r.stagnationOK = underLimit(r.stagnationDropPa);
r.formPressureOK = underLimit(r.formTotalPa);
r.flowOK = NaN;
% Численная невязка не должна превращать пограничный расход в уверенный вывод.
r.flowAtLimit = isfinite(r.balanceQ) && abs(r.motorQ-.70)<=abs(r.balanceQ)+1e-9;
if isfinite(r.motorQ) && ~r.flowAtLimit, r.flowOK = double(r.motorQ>=.70); end
end

function ok = underLimit(dp)
ok = NaN;
if isfinite(dp), ok = double(dp<=530); end
end

function p0 = flowMean(rawP,rawU,name,m,phi,direction,factor,rho)
ids = m.patch.(name);
q = max(direction*phi(ids),0);
p0 = NaN;
data = patchBlock(rawU,name);
if sum(q)<=0 || isempty(regexp(data,'(?<!\w)value\s+(unif|nonunif)','once')), return; end
vel = vectors(data,'value',numel(ids));
p = factor*patchValues(rawP,name,m);
p0 = sum(q.*(p+rho*sum(vel.^2,2)/2))/sum(q);
end

function v = vectors(raw,key,n)
tok = regexp(raw,['(?<!\w)' key '\s+(uniform|nonuniform)\s+([^;]+);'],'tokens','once');
assert(~isempty(tok),'Пропущено векторное поле %s.',key);
txt = tok{2};
start = find(txt=='(',1);
v = reshape(sscanf(regexprep(txt(start:end),'[()]',' '),'%f'),3,[])';
if strcmp(tok{1},'uniform'), v = repmat(v,n,1); end
assert(size(v,1)==n && all(isfinite(v),'all'),'Неполное поле скорости.');
end

function dims = dimensions(raw)
tok = regexp(raw,'(?<!\w)dimensions\s*\[([^\]]+)\]','tokens','once');
assert(~isempty(tok),'Пропущена размерность поля.');
dims = sscanf(tok{1},'%f')';
end

function body = patchBlock(raw,name)
tok = regexp(raw,['(?<!\w)' name '\s*\{([^{}]*)\}'],'tokens','once');
assert(~isempty(tok),'Нет данных на границе %s.',name);
body = tok{1};
end

function values = patchValues(raw,name,m)
values = expand(foamScalar(patchBlock(raw,name),'value'),numel(m.patch.(name)));
end

function v = expand(v,n)
if isscalar(v), v = repmat(v,n,1); end
assert(numel(v)==n,'Число значений поля не совпадает с сеткой.');
end

function p = areaMean(v,a)
p = sum(a.*v)/sum(a);
end

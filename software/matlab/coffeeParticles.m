function batch = coffeeParticles(r,radiusMm,material,count,duration,opts)
% Разреженная порция частиц в выбранном конечном поле OpenFOAM.
% Радиус задаёт массу и аэродинамический диаметр. Границы пересекает центр.
arguments
    r
    radiusMm
    material
    count
    duration
    opts.maxStep (1,1) double {mustBeFinite,mustBePositive} = 1e-4
    opts.restitution (1,1) double {mustBeInRange(opts.restitution,0,1)} = .8
    opts.friction (1,1) double {mustBeNonnegative,mustBeFinite} = 0
    opts.inletFactor (1,1) double {mustBeInRange(opts.inletFactor,0,1)} = 1
    opts.nodal (1,1) logical = false
    opts.dispersion (1,1) logical = false
    opts.detail (1,1) logical = true
    opts.filterEfficiencyPct (1,1) double {mustBeReal} = NaN
    opts.seed (1,1) double {mustBeInteger,mustBeInRange(opts.seed,0,4294967295)} = 60
end
grain = coffeeGrain(radiusMm,material);
assert(isnan(opts.filterEfficiencyPct) || (opts.filterEfficiencyPct>=0 && opts.filterEfficiencyPct<=100), ...
    'Задайте эффективность фильтра в процентах от 0 до 100 либо NaN.');
validateattributes(count,{'numeric'},{'real','scalar','integer','positive','finite'});
validateattributes(duration,{'numeric'},{'real','scalar','finite','positive'});
assert(~isempty(r.U),'Откройте расчёт с сохранённым полем скорости U.');
inlet = unique(r.mesh.f(r.mesh.patch.inlet,:));
pMin = min(r.mesh.v(inlet,:),[],1);
pMax = max(r.mesh.v(inlet,:),[],1);
side = pMax(2:3)-pMin(2:3);
assert(grain.diameterM<min(side),'Диаметр частицы должен быть меньше ширины и высоты входного канала.');
mesh = coffeeMesh(r,opts.dispersion);
if opts.dispersion
    stream = RandStream('mrg32k3a','Seed',opts.seed);
end
useFlux = mesh.fluxMode && ~opts.nodal;
if ~mesh.fluxMode && ~opts.nodal
    warning('CN15:noFlux','Нет поля phi. Используется узловое приближение U без сохранения потоков.');
end
speed = r.cfg.Q_SI/prod(side);
% Одинаковая последовательность точек выпуска при каждом опыте.
ij = (1:count)';
fraction = mod([ij*(sqrt(5)-1)/2 ij*(sqrt(2)-1)]+[.14 .27],1);
centreYZ = pMin(2:3)+grain.diameterM/2+fraction.*(side-grain.diameterM);
start = [repmat(pMax(1)-1e-8*r.cfg.D,count,1) centreYZ];
tets = pointLocation(mesh.tr,start);
assert(all(isfinite(tets)),'Не удалось поместить частицы во входной канал.');
batch.grain = grain;
batch.airFolder = r.folder;
batch.airConfig = r.cfg;
batch.airTime_s = r.time;
batch.airSummary = struct('filterPa',r.filterPa,'totalPa',r.totalPa,'motorQ',r.motorQ);
if isfield(r,'stagnationDropPa')
    batch.airSummary.stagnationDropPa = r.stagnationDropPa;
end
batch.options = opts;
batch.useFlux = useFlux;
batch.pipeEntry_s = nan(count,1);
batch.boxEntry_s = nan(count,1);
batch.wallHits = zeros(count,1);
batch.path_m = cell(count,1);
batch.pathEnd = cell(count,1);
batch.time_s = linspace(0,duration,max(121,ceil(duration/.001)+1))';
batch.xyz_m = nan(numel(batch.time_s),3,count);
batch.stopTime_s = zeros(count,1);
batch.status = strings(count,1);
particleTimes = batch.time_s;
hasFilter = isfield(r.cfg,'filterK') && r.cfg.filterK>0;
closed = isfield(r.cfg,'bottomBC') && strcmp(r.cfg.bottomBC,'closed');
mouthTag = "двигатель";
if ~isfield(r.mesh.patch,'filterFront'), mouthTag = "устье трубы"; end
for k=1:count
    if opts.dispersion, stream.Substream=k; end
    [batch.xyz_m(:,:,k), batch.stopTime_s(k), batch.status(k), ...
        batch.pipeEntry_s(k), batch.boxEntry_s(k), batch.wallHits(k), ...
        batch.path_m{k},batch.pathEnd{k}] = ...
        track(start(k,:),tets(k));
end
[batch.particles,batch.efficiency] = particleResults(batch);

    function [xyz,stop,status,tPipe,tBox,hits,path,last] = track(pos,tet)
        xyz = nan(numel(particleTimes),3);
        xyz(1,:) = pos;
        % На поворотах линия через одни только кадры может пересечь стенку.
        path = []; last = [];
        if opts.detail
            path = zeros(4096,3); path(1,:) = pos;
            nPath = 1; last = ones(size(particleTimes));
        end
        t = 0;
        vel = [-speed*opts.inletFactor 0 0];
        tPipe = NaN; tBox = NaN; hits = 0;
        renew = 0; fluct = [0 0 0];
        status = "в потоке";
        stalls = 0;
        for sample=2:numel(particleTimes)
            target = particleTimes(sample);
            while t<target && status=="в потоке"
                nodes = mesh.T(tet,:);
                grad = [mesh.g0(tet,:);mesh.g1(tet,:);mesh.g2(tet,:);mesh.g3(tet,:)];
                weights = (pos-mesh.P(nodes(1),:))*grad';
                weights(1) = weights(1)+1;
                dt = min(target-t,opts.maxStep);
                if useFlux
                    u = mesh.flowCentre(tet,:)+mesh.slope(tet)*(pos-mesh.centre(tet,:));
                else
                    u = weights*mesh.U(nodes,:);
                    dt = min(dt,.55*mesh.h(tet)/max([.1 norm(u) norm(vel)]));
                end
                if opts.dispersion
                    % Вариант случайных блужданий. Три независимые компоненты,
                    % одна реализация на время жизни/пересечения вихря.
                    if t>=renew
                        cellNum = mesh.cellId(tet);
                        ratio = .16432*sqrt(mesh.k(cellNum))/max(norm(vel-u),eps);
                        renew = t+mesh.eddyTime(cellNum)*min(1,ratio);
                        fluct = randn(stream,1,3);
                        if mesh.k(cellNum)==0
                            renew = t+dt;
                            fluct = [0 0 0];
                        end
                    end
                    u = u+(weights*mesh.sigma(nodes))*fluct;
                    dt = min([dt,renew-t,.55*mesh.h(tet)/max([.1 norm(u) norm(vel)])]);
                end
                % Сопротивление Шиллера–Наумана, тяжесть и архимедова сила.
                re = r.cfg.rho*norm(u-vel)*grain.diameterM/r.cfg.mu;
                drag = 1+.15*re^.687;
                if re>=1000, drag=.44*re/24; end
                tau = grain.densityKgM3*grain.diameterM^2/(18*r.cfg.mu*drag);
                if re>1, dt=min(dt,.25*tau); end
                eq = u+[0 0 -9.80665*(1-r.cfg.rho/grain.densityKgM3)*tau];
                [dt,face,dx,vel] = coffeeStep(weights,grad,vel,eq,tau,dt);
                pos = pos+dx;
                t = min(target,t+dt);
                if opts.detail && (face>0 || t>=target)
                    nPath = nPath+1;
                    if nPath>size(path,1), path(2*size(path,1),3)=0; end
                    path(nPath,:) = pos;
                end
                if face>0
                    neighbour = mesh.adj(tet,face);
                    tag = mesh.tag(tet);
                    if face==1 && vel(3)>0
                        if mesh.section(tet)==1 && isnan(tPipe), tPipe=t; end
                        if mesh.section(tet)==2 && isnan(tBox), tBox=t; end
                    end
                    if face==1 && (tag==5 || tag==6) && hasFilter
                        status = "достиг фильтра";
                    elseif isfinite(neighbour)
                        tet = neighbour;
                    elseif face==1 && tag==7
                        status = "на липком экране";
                    elseif face==1 && tag==4
                        wallN = -grad(face,:)/norm(grad(face,:));
                        hits = hits+1;
                        vn = max(0,dot(vel,wallN));
                        vt = vel-vn*wallN;
                        % Скольжение без вращения. Импульс трения не меняет знак vt.
                        loss = min(1,opts.friction*(1+opts.restitution)*vn/max(norm(vt),eps));
                        vel = (1-loss)*vt-opts.restitution*vn*wallN;
                    elseif face==1 && tag==3
                        if closed, status="на дне"; else, status="пылевыпуск"; end
                    elseif face==1 && tag==2
                        status = mouthTag;
                    elseif face==1 && tag==1
                        status = "возврат на вход";
                    else
                        error('Нарушена связность тетраэдров расчётной сетки.');
                    end
                    if status=="в потоке"
                        pos = pos+1e-9*(mesh.centre(tet,:)-pos);
                    end
                end
                if face>0 && dt<1e-14
                    stalls = stalls+1;
                    assert(stalls<500,'Частица остановилась на стыке ячеек.');
                else
                    stalls = 0;
                end
            end
            xyz(sample,:) = pos;
            if opts.detail, last(sample)=nPath; end
            if status~="в потоке"
                xyz(sample:end,:) = repmat(pos,numel(particleTimes)-sample+1,1);
                if opts.detail, last(sample:end)=nPath; end
                break
            end
        end
        stop = t;
        if opts.detail, path=path(1:nPath,:); end
    end
end

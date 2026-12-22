function result = Cyclone(mode,params,folder)
% ЦН-15. Без аргументов открывает окно подготовки и просмотра поля.
project = fileparts(mfilename('fullpath'));
project = char(java.io.File(project).toPath().toRealPath(javaArray('java.nio.file.LinkOption',0)).toString());
if nargin==0
    result = cycloneWindow(project);
    return
end
if nargin<2, params = struct(); end
base = struct('Dmm',60,'Q',1.5,'rho',1.2,'mu',1.81e-5, ...
    'level','coarse','endTime',10,'maxCo',.8,'suctionPa',0, ...
    'filterK',415.6,'filterThicknessMm',1,'screenThicknessMm',3,'filterFromMotorMm',16,'motorMm',56, ...
    'tubeWallMm',.5,'seatMm',10,'bottomBC','open', ...
    'binDiameterMm',75,'binHeightMm',65);
if strcmp(mode,'defaults'), result = base; return; end
if strcmp(mode,'read'), result = cycloneResult(folder); return; end
for name = string(fieldnames(params))'
    assert(isfield(base,name),'Неизвестный параметр %s.',name);
    base.(name) = params.(name);
end
cfg = config(base);
switch mode
    case 'config'
        result = cfg;
    case 'prepare'
        result = prepare(project,cfg);
    case 'current'
        result = latest(project,cfg.caseKey);
    case 'run'
        input = prepare(project,cfg);
        here = fullfile(project,'runs');
        ensureDir(here);
        result = tempname(here);
        [ok,msg] = copyfile(input,result);
        assert(ok,'%s',msg);
        old = pwd;
        restore = onCleanup(@()cd(old));
        cd(result);
        if ispc
            cmd = 'wsl.exe -d Ubuntu -- bash ../../tools/run_foam.sh';
        else
            cmd = 'bash ../../tools/run_foam.sh';
        end
        status = system(cmd,'-echo');
        assert(status==0,'OpenFOAM завершился с ошибкой. Журналы в %s',result);
        finishAirRun(result);
    otherwise
        error('Неизвестная команда %s.',mode);
end
end

function c = config(p)
c = p;
positive = ["Dmm","Q","rho","mu","endTime","maxCo","filterFromMotorMm", ...
    "motorMm","tubeWallMm","filterThicknessMm","screenThicknessMm","binDiameterMm","binHeightMm"];
for key = positive
    validateattributes(p.(key),{'numeric'},{'real','scalar','positive','finite'},'',key);
end
for key = ["filterK","suctionPa","seatMm"]
    validateattributes(p.(key),{'numeric'},{'real','scalar','nonnegative','finite'},'',key);
end
levels = meshLevels();
assert(ismember(string(p.bottomBC),["open","closed"]) && ismember(string(p.level),levels.key), ...
    'Проверьте вариант пылесброса и разрешение сетки.');
assert(p.screenThicknessMm<=3,'Экран должен помещаться в прорези шириной 3 мм.');
assert(p.seatMm<.30*p.Dmm,'Посадка превышает свободную длину трубы.');
assert(p.tubeWallMm<.04*p.Dmm,'Наружный радиус трубы выходит за блок устья.');
assert(p.motorMm<1.25*p.Dmm,'Диаметр входа вентилятора должен быть меньше ширины короба.');
assert(p.filterFromMotorMm<.95*p.Dmm-3,'Фильтр должен помещаться между последним экраном и двигателем.');
assert(~strcmp(p.bottomBC,'closed') || p.binDiameterMm>.4*p.Dmm,'Сборник должен быть шире пылевыпускного отверстия.');
c.withBox = true;
c.boxRatio = [3.75 1.25 1.25];
c.D = c.Dmm/1000;
c.hinRatio = 1.74-.30;
c.hin = c.hinRatio*c.D;
c.Q_SI = c.Q/60;
c.filterOffset = 3.125-c.filterFromMotorMm/c.Dmm;
c.writeInterval = c.endTime/20;
c.modelVersion = 2; % Сетка с равновеликими гранями фильтра. Раздельный кэш v1/v2.
geo = struct('version',c.modelVersion);
for key = ["Dmm","level","tubeWallMm","motorMm","seatMm","screenThicknessMm","bottomBC","filterFromMotorMm"]
    geo.(key) = p.(key);
end
if strcmp(p.bottomBC,'closed')
    geo.bin = [p.binHeightMm p.binDiameterMm];
end
c.meshKey = digest(geo);
c.caseKey = digest(c);
catalog = filterList();
row = find(catalog.K==c.filterK,1);
if isempty(row)
    c.filterName = 'Свой коэффициент';
else
    c.filterName = char(catalog.name(row));
end
end

function key = digest(s)
h = java.security.MessageDigest.getInstance('SHA-256');
bytes = typecast(h.digest(uint8(jsonencode(s))),'uint8');
key = lower(reshape(dec2hex(bytes,2).',1,[]));
end

function dst = prepare(root,c)
inputs = fullfile(root,'inputs');
meshes = fullfile(root,'meshes');
ensureDir(inputs); ensureDir(meshes);
dst = fullfile(inputs,c.caseKey);
if isfolder(dst), return; end
mesh = fullfile(meshes,c.meshKey);
if ~isfolder(mesh)
    tmp = tempname(meshes);
    mkdir(tmp);
    cleanup = onCleanup(@() discard(tmp));
    cycloneMesh(tmp,c);
    publish(tmp,mesh);
    clear cleanup
end
tmp = tempname(inputs);
[ok,msg] = copyfile(mesh,tmp);
assert(ok,'%s',msg);
cleanup = onCleanup(@() discard(tmp));
foamSettings(tmp,c);
writelines(string(jsonencode(c,'PrettyPrint',true)),fullfile(tmp,'caseConfig.json'),'Encoding','UTF-8');
publish(tmp,dst);
end

function publish(tmp,dst)
if ~java.io.File(tmp).renameTo(java.io.File(dst)) && ~isfolder(dst)
    error('Не удалось сохранить %s.',dst);
end
end

function discard(tmp)
if isfolder(tmp), rmdir(tmp,'s'); end
end

function ensureDir(folder)
if ~isfolder(folder), mkdir(folder); end
end

function folder = latest(root,key)
folder = '';
files = dir(fullfile(root,'runs','*','completed.txt'));
[~,order] = sort([files.datenum],'descend');
for i = order
    if strcmp(strtrim(fileread(fullfile(files(i).folder,files(i).name))),key)
        folder = files(i).folder;
        return
    end
end
end
